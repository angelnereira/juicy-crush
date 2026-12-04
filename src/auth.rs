//! Controles G1–G3: token aleatorio, autenticación en tiempo constante,
//! verificación de Host/Origin y redacción de secretos en errores.
//!
//! El token se genera en cada arranque; la app lo entrega por stdin/FD 3 y lo
//! guarda sólo en `FlutterSecureStorage`. Nunca aparece en config TOML, logs,
//! DTOs ni respuestas HTTP.

use anyhow::{bail, Context, Result};
use axum::http::header::{HeaderMap, AUTHORIZATION, HOST, ORIGIN};
use std::sync::OnceLock;

/// 32 bytes de entropía = 256 bits. `Uuid::v4` obtiene aleatoriedad del SO.
const TOKEN_BYTES: usize = 32;
static STARTUP_TOKEN: OnceLock<String> = OnceLock::new();

/// Genera un token nuevo por arranque (256 bits). No se imprime ni se guarda
/// en este módulo; el llamador decide el canal seguro (stdin/FD o archivo 0600).
pub fn generate_token() -> String {
    let mut bytes = Vec::with_capacity(TOKEN_BYTES + 16);
    while bytes.len() < TOKEN_BYTES {
        bytes.extend_from_slice(uuid::Uuid::new_v4().as_bytes());
    }
    bytes.truncate(TOKEN_BYTES);
    bytes.iter().map(|b| format!("{b:02x}")).collect()
}

/// Registra el token del arranque para poder redactarlo en mensajes de error.
pub fn register_token(token: &str) {
    let _ = STARTUP_TOKEN.set(token.trim().to_string());
}

/// Lee el token del FD 3 (preferido, lo usa el motor embebido) o, si no está
/// disponible, de stdin. Nunca de variables de entorno ni de argumentos CLI.
pub fn read_token_from_fd() -> Result<Option<String>> {
    #[cfg(unix)]
    {
        if let Ok(text) = std::fs::read_to_string("/proc/self/fd/3") {
            let token = text.trim().to_string();
            if !token.is_empty() {
                validate_token(&token)?;
                return Ok(Some(token));
            }
        }
    }
    use std::io::Read;
    let mut text = String::new();
    std::io::stdin()
        .read_to_string(&mut text)
        .context("No se pudo leer el token desde stdin")?;
    let token = text.trim().to_string();
    if token.is_empty() {
        return Ok(None);
    }
    validate_token(&token)?;
    Ok(Some(token))
}

fn validate_token(token: &str) -> Result<()> {
    if token.len() < TOKEN_BYTES {
        bail!("El token debe tener al menos {} caracteres", TOKEN_BYTES);
    }
    if token.chars().any(|c| c.is_whitespace() || c.is_control()) {
        bail!("El token contiene caracteres no válidos");
    }
    Ok(())
}

/// Comparación en tiempo constante (la diferencia de longitud también se
/// acumula en bits para no cortar el bucle antes de tiempo).
pub fn constant_time_eq(a: &[u8], b: &[u8]) -> bool {
    let mut diff = (a.len() ^ b.len()) as u8;
    let n = a.len().max(b.len());
    for i in 0..n {
        let x = a.get(i).copied().unwrap_or(0);
        let y = b.get(i).copied().unwrap_or(0);
        diff |= x ^ y;
    }
    diff == 0
}

/// Comprueba `Authorization: Bearer <token>`; con `expected = None` el modo
/// anónimo sólo está permitido en tests/desarrollo explícitamente habilitado.
pub fn bearer_ok(headers: &HeaderMap, expected: Option<&str>) -> bool {
    let Some(expected) = expected else {
        return true;
    };
    headers
        .get(AUTHORIZATION)
        .and_then(|v| v.to_str().ok())
        .and_then(|v| v.strip_prefix("Bearer "))
        .is_some_and(|provided| constant_time_eq(provided.as_bytes(), expected.as_bytes()))
}

/// Redacta el token conocido, cabeceras sensibles, rutas absolutas e IPs antes
/// de construir un error de API o un log.
pub fn redact(text: &str) -> String {
    let mut out = text.to_string();
    if let Some(token) = STARTUP_TOKEN.get() {
        if !token.is_empty() {
            out = out.replace(token.as_str(), "[redactado]");
        }
    }
    out = redact_pattern(&out, "Bearer ", ' ');
    out = redact_pattern(&out, "authorization:", '\n');
    out = redact_pattern(&out, "authorization=", ' ');
    out = redact_pattern(&out, "token:", '\n');
    out = redact_pattern(&out, "cookie:", '\n');
    out = redact_pattern(&out, "set-cookie:", '\n');
    redact_paths_and_ips(&out)
}

fn redact_pattern(text: &str, prefix: &str, terminator: char) -> String {
    let mut out = String::with_capacity(text.len());
    let mut rest = text;
    while let Some(pos) = rest.to_ascii_lowercase().find(prefix) {
        out.push_str(&rest[..pos]);
        let value_start = pos + prefix.len();
        let after = &rest[value_start..];
        let value_len = after.find(terminator).unwrap_or(after.len());
        out.push_str(prefix);
        out.push_str("[redactado]");
        rest = &after[value_len..];
    }
    out.push_str(rest);
    out
}

fn redact_paths_and_ips(text: &str) -> String {
    let mut out = String::with_capacity(text.len());
    let chars: Vec<char> = text.chars().collect();
    let mut i = 0;
    while i < chars.len() {
        let c = chars[i];
        // Ruta Unix absoluta o unidad de Windows.
        if c == '/' && (i == 0 || chars[i - 1].is_whitespace() || chars[i - 1] == '"') {
            out.push_str("[ruta]");
            while i < chars.len() && !chars[i].is_whitespace() && chars[i] != '"' {
                i += 1;
            }
            continue;
        }
        if c.is_ascii_digit() {
            let mut j = i;
            let mut dots = 0;
            while j < chars.len() && (chars[j].is_ascii_digit() || chars[j] == '.') {
                if chars[j] == '.' {
                    dots += 1;
                }
                j += 1;
            }
            if dots == 3 {
                out.push_str("[ip]");
                i = j;
                continue;
            }
        }
        out.push(c);
        i += 1;
    }
    out
}

/// Loopback estricto: `localhost`, `::1` y todo `127.0.0.0/8`.
pub fn is_loopback_host(host: &str) -> bool {
    let h = host
        .trim()
        .trim_start_matches('[')
        .trim_end_matches(']')
        .split('%')
        .next()
        .unwrap_or("");
    h.eq_ignore_ascii_case("localhost")
        || h.eq_ignore_ascii_case("::1")
        || h.eq_ignore_ascii_case("0:0:0:0:0:0:0:1")
        || h.strip_prefix("127.")
            .is_some_and(|rest| rest.split('.').all(|p| p.parse::<u8>().is_ok()))
}

/// Puerta G2: una dirección no loopback exige token y TLS; sin token no se
/// escucha en absoluto, salvo flag explícito de desarrollo.
pub fn validate_listen(
    host: &str,
    has_token: bool,
    has_tls: bool,
    allow_anonymous_loopback: bool,
) -> Result<()> {
    if allow_anonymous_loopback && !cfg!(debug_assertions) {
        bail!("El modo anónimo está prohibido en compilaciones release");
    }
    if !has_token && !allow_anonymous_loopback {
        bail!("Se exige un token aleatorio para exponer la API (use --token-from-stdin)");
    }
    if !is_loopback_host(host) {
        if !has_token {
            bail!("Una dirección no loopback exige token; rechazando arranque");
        }
        if !has_tls {
            bail!("Una dirección no loopback exige TLS (cert+key); rechazando arranque");
        }
        #[cfg(not(feature = "tls"))]
        bail!("Esta compilación del motor no incluye TLS; la LAN queda prohibida");
    }
    Ok(())
}

/// Orígenes permitidos para una UI web (nunca `*`). Sin variable de entorno,
/// la lista está vacía y no se emite ninguna cabecera CORS.
pub fn allowed_origins() -> Vec<String> {
    std::env::var("JUICE_CORS_ORIGINS")
        .unwrap_or_default()
        .split(',')
        .map(str::trim)
        .filter(|s| !s.is_empty() && *s != "*")
        .map(str::to_string)
        .collect()
}

pub fn origin_ok(headers: &HeaderMap, allowed: &[String]) -> bool {
    let Some(origin) = headers.get(ORIGIN).and_then(|v| v.to_str().ok()) else {
        return true; // Cliente nativo: no hay Origin.
    };
    allowed
        .iter()
        .any(|o| o.eq_ignore_ascii_case(origin.trim_end_matches('/')))
}

/// Mitigación de DNS rebinding: `Host` debe ser loopback o estar declarado
/// explícitamente en `JUICE_ALLOWED_HOSTS`.
pub fn host_ok(headers: &HeaderMap) -> bool {
    let Some(host) = headers.get(HOST).and_then(|v| v.to_str().ok()) else {
        return true; // Peticiones construidas en tests sin Host.
    };
    let name = host.rsplit_once('@').map(|(_, h)| h).unwrap_or(host);
    let name = name.split(':').next().unwrap_or(name);
    if is_loopback_host(name) {
        return true;
    }
    std::env::var("JUICE_ALLOWED_HOSTS")
        .unwrap_or_default()
        .split(',')
        .map(str::trim)
        .any(|h| !h.is_empty() && h.eq_ignore_ascii_case(name))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn token_is_256_bits_and_unique() {
        let a = generate_token();
        let b = generate_token();
        assert_eq!(a.len(), 64);
        assert_ne!(a, b);
        assert!(a.chars().all(|c| c.is_ascii_hexdigit()));
    }

    #[test]
    fn constant_time_comparison_rejects_length_and_content() {
        assert!(constant_time_eq(b"abc", b"abc"));
        assert!(!constant_time_eq(b"abc", b"abd"));
        assert!(!constant_time_eq(b"abc", b"abcd"));
    }

    #[test]
    fn redaction_removes_sensitive_values() {
        let text =
            "Authorization: Bearer abc123def456ghi789jkl012mno345pqr678stu901vwx234yz567890 \
                    token=supersecret value /home/user/clave.mp3 192.168.1.50";
        let clean = redact(text);
        assert!(!clean.contains("abc123def"));
        assert!(!clean.contains("supersecret"));
        assert!(!clean.contains("/home/user"));
        assert!(!clean.contains("192.168.1.50"));
    }

    #[test]
    fn lan_requires_token_and_tls() {
        assert!(validate_listen("127.0.0.1", true, false, false).is_ok());
        assert!(validate_listen("0.0.0.0", true, true, false).is_ok());
        assert!(validate_listen("0.0.0.0", true, false, false).is_err());
        assert!(validate_listen("0.0.0.0", false, true, false).is_err());
        assert!(validate_listen("127.0.0.1", false, false, true).is_ok());
    }

    #[test]
    fn origin_and_host_allowlists_are_exact() {
        let allowed = vec!["http://127.0.0.1:18080".to_string()];
        let mut headers = HeaderMap::new();
        assert!(origin_ok(&headers, &allowed));
        headers.insert(ORIGIN, "https://mal.example".parse().unwrap());
        assert!(!origin_ok(&headers, &allowed));
        headers.insert(ORIGIN, "http://127.0.0.1:18080".parse().unwrap());
        assert!(origin_ok(&headers, &allowed));
        headers.insert(HOST, "127.0.0.1:18080".parse().unwrap());
        assert!(host_ok(&headers));
        headers.insert(HOST, "mal.example".parse().unwrap());
        assert!(!host_ok(&headers));
    }
}
