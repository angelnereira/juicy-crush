#!/usr/bin/env bash
# Verifica que la implementación F1-F3 sólo contiene patrones propios (R):
# sin endpoints de terceros, sin firma/POT/Innertube, sin tabla itag→calidad,
# sin sockets salientes. No sustituye a `cargo test` ni a `flutter test`.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

FILES=(
  src/media_format.rs
  src/range_transport.rs
  src/session_cache.rs
  src/feature_flags.rs
  app/lib/url_normalizer.dart
  app/lib/data/metadata_mapper.dart
  app/lib/data/quality_option.dart
  app/lib/widgets/quality_selector.dart
)

# Patrones prohibidos en líneas de código (se ignoran comentarios //, /// y //!).
FORBIDDEN='youtubei|googlevideo|/videoplayback|signatureCipher|poToken|po_token|pot=|getPoIntegrityToken|descramble_nsig|BotGuard|thejeu\.com|snaptube|TcpStream|TcpListener|reqwest|hyper::Client|std::net'
# Tablas literales itag→calidad (convención del servicio, nunca evidencia del APK).
ITAG_TABLE='(itag[[:space:]]*(=|->|:)[[:space:]]*1[0-9]{1,2}|18[[:space:]]*->[[:space:]]*360|137[[:space:]]*->[[:space:]]*1080|140[[:space:]]*->[[:space:]]*128)'

fail=0
for f in "${FILES[@]}"; do
  if [[ ! -f "$f" ]]; then
    echo "[boundary] FALTA $f"; fail=1; continue
  fi
  # Las entradas de denylist (literales entre comillas que el contrato RECHAZA)
# no son uso de terceros: se excluyen antes de buscar patrones.
  code="$(grep -vE '^[[:space:]]*(//|///|//!|#)' "$f" \
    | grep -vE '^[[:space:]]*"(signatureCipher|poToken|sig|sts|n|s|sp|pot|url)",?[[:space:]]*$' \
    || true)"
  if printf '%s\n' "$code" | grep -Ein "$FORBIDDEN" >/dev/null; then
    echo "[boundary] PATRÓN DE TERCEROS EN $f:"
    printf '%s\n' "$code" | grep -Ein "$FORBIDDEN" | head -5
    fail=1
  fi
  if printf '%s\n' "$code" | grep -Ein "$ITAG_TABLE" >/dev/null; then
    echo "[boundary] TABLA itag FABRICADA EN $f:"
    printf '%s\n' "$code" | grep -Ein "$ITAG_TABLE" | head -5
    fail=1
  fi
  lines=$(printf '%s\n' "$code" | grep -cvE '^[[:space:]]*$' || true)
  echo "[boundary] OK $f ($lines líneas de código)"
done

if (( fail )); then
  echo "[boundary] RESULTADO: RECHAZADO"; exit 1
fi
echo "[boundary] RESULTADO: OK — 0 endpoints de terceros, 0 firma/POT, 0 tablas itag, 0 sockets"
