//! B-05 / B-4 · contrato tipado de formato/calidad sobre fixtures sintéticos
//! propios. FR-004 / NFR-007. `0` sockets, `0` ejecuciones del APK, `0`
//! endpoints de terceros, `0` crates nuevos, `0` valores numéricos de
//! identificador de servicio. Los valores son etiquetas opacas de diseño.

use juicy_crush::media_format::*;
use serde_json::{json, Value};

/// Fixture sintético con las dos listas simuladas. Los identificadores son
/// opacos y los numéricos son medidas propias del fixture, nunca catálogo.
/// Cada campo va en su propia línea para que la guarda pueda inspeccionarlo.
const FIXTURE: &str = r#"{
  "formats": [
    {
      "itag": "fmt-mux-a",
      "mimeType": "video/mp4",
      "contentLength": 4096,
      "bitrate": 256000,
      "qualityLabel": "etiqueta-propia-a",
      "audioQuality": "propia",
      "audioChannels": 2,
      "width": 640,
      "height": 360,
      "fps": 30,
      "origin": "fixture:sintetico",
      "catalog": "local"
    },
    {
      "itag": "fmt-solo-audio",
      "mimeType": "audio/mp4",
      "bitrate": 128000,
      "origin": "fixture:sintetico",
      "catalog": "local"
    },
    {
      "origin": "fixture:sintetico"
    }
  ],
  "adaptiveFormats": [
    {
      "itag": "adp-video-a",
      "mimeType": "video/webm",
      "bitrate": 256000,
      "qualityLabel": "etiqueta-propia-b",
      "width": 1280,
      "height": 720,
      "fps": 30,
      "origin": "fixture:sintetico",
      "catalog": "local"
    },
    {
      "itag": "fmt-mux-a",
      "mimeType": "audio/mp4",
      "bitrate": 64000,
      "origin": "fixture:sintetico",
      "catalog": "local"
    }
  ]
}"#;

fn streaming() -> StreamingData {
    StreamingData::from_json(FIXTURE).expect("fixture sintético válido")
}

#[test]
fn fixture_sintetico_formats_y_adaptive_formats_con_campos_opcionales() {
    let data = streaming();
    assert_eq!(data.formats.len(), 3);
    assert_eq!(data.adaptive_formats.len(), 2);
    assert_eq!(data.all().len(), 5);

    let first = &data.formats[0];
    assert_eq!(first.id.as_deref(), Some("fmt-mux-a"));
    assert_eq!(first.mime_type.as_deref(), Some("video/mp4"));
    assert_eq!(first.content_length, Some(4096));
    assert_eq!(first.bitrate, Some(256000));
    assert_eq!(first.audio_channels, Some(2));
    assert_eq!(first.origin.as_deref(), Some("fixture:sintetico"));
    assert_eq!(first.catalog, FormatCatalog::Local);
    assert_eq!(first.version, CONTRACT_VERSION);

    // Un descriptor sin campos conserva todos los `Option` ausentes.
    let vacio: Format = serde_json::from_str("{}").expect("contrato con defaults");
    assert_eq!(vacio, Format::default());
    assert_eq!(vacio.catalog, FormatCatalog::Unknown);
    assert_eq!(data.formats[2].id, None);

    // Roundtrip serde del payload, sin pérdida ni valores añadidos.
    let value = serde_json::to_value(&data).expect("serializa");
    let vuelta: StreamingData = serde_json::from_value(value).expect("deserializa");
    assert_eq!(vuelta, data);
}

#[test]
fn campos_ausentes_declaran_unknown_y_no_inventan_valores() {
    let f: Format = serde_json::from_str("{}").expect("contrato con defaults");
    let report = DescriptorValidator::default().validate(std::slice::from_ref(&f));
    assert_eq!(report.catalog, FormatCatalog::Unknown);
    assert_eq!(report.descriptors.len(), 1);

    let d = &report.descriptors[0];
    assert_eq!(d.status, DescriptorStatus::Unknown);
    assert_eq!(d.catalog, FormatCatalog::Unknown);
    assert_eq!(
        d.unknown,
        DESCRIPTOR_FIELDS
            .iter()
            .map(|s| (*s).to_string())
            .collect::<Vec<_>>()
    );
    assert!(d.reasons.iter().all(|r| r.starts_with("unknown(field=")));
    assert!(report.reasons.contains(&"unknown(catalog)".to_string()));
    for campo in DESCRIPTOR_FIELDS {
        assert!(d.reasons.contains(&format!("unknown(field={campo})")));
    }
    // Sin identificador no se fabrica ninguna opción de calidad.
    assert!(QualityOption::from_format(&f).is_none());
}

#[test]
fn validador_duplicados_denylist_y_campos_ausentes_es_determinista() {
    let formats = streaming().all();
    let validator = DescriptorValidator::new(&["adp-video-a"]);
    let a = validator.validate(&formats);
    let b = validator.validate(&formats);
    assert_eq!(a, b);
    assert_eq!(a.descriptors.len(), 5);

    assert_eq!(a.descriptors[0].status, DescriptorStatus::Declared);
    assert!(a.descriptors[0].unknown.is_empty());
    assert_eq!(
        a.descriptors[4].status,
        DescriptorStatus::Duplicate("duplicate(id=fmt-mux-a)".to_string())
    );
    assert_eq!(
        a.descriptors[3].status,
        DescriptorStatus::Denied("denylist(id=adp-video-a)".to_string())
    );
    assert_eq!(a.descriptors[2].status, DescriptorStatus::Unknown);
    assert!(a.reasons.windows(2).all(|w| w[0] <= w[1]));
    assert!(a.reasons.contains(&"duplicate(id=fmt-mux-a)".to_string()));
    assert!(a.reasons.contains(&"denylist(id=adp-video-a)".to_string()));

    // La denylist es un conjunto: repetir entradas no cambia la salida.
    let repetida = DescriptorValidator::new(&["adp-video-a", "adp-video-a"]);
    assert_eq!(repetida.validate(&formats), a);
    // Ningún identificador de la salida es un número inventado.
    assert!(a.descriptors.iter().all(|d| d
        .id
        .as_deref()
        .map(|s| !s.chars().all(|c| c.is_ascii_digit()))
        .unwrap_or(true)));
    let serializado = serde_json::to_string(&a).expect("reporte serializable");
    assert_eq!(
        serde_json::from_str::<Value>(&serializado).expect("json"),
        serde_json::to_value(&a).expect("valor")
    );
}

#[test]
fn contrato_no_transporta_url_firma_ni_campos_de_cipher() {
    let f = streaming().formats[0].clone();
    let value = serde_json::to_value(&f).expect("serializa");
    let d = FormatDescriptor::from_format(&f);
    let descriptor = serde_json::to_value(&d).expect("serializa");
    let opcion =
        serde_json::to_value(QualityOption::from_format(&f).expect("opción")).expect("serializa");
    for prohibido in DENIED_FIELDS {
        assert!(value.get(prohibido).is_none());
        assert!(descriptor.get(prohibido).is_none());
        assert!(opcion.get(prohibido).is_none());
    }

    // Campos prohibidos en un payload: se reportan, nunca se transportan.
    let payload: Value = json!({
      "formats": [{"itag": "fmt-local", "mimeType": "audio/mp4", "url": "https://example.invalid/audio", "n": "x"}],
      "adaptiveFormats": [{"itag": "adp-local", "signatureCipher": "x", "sp": "y", "pot": "z"}]
    });
    let esperados = vec![
        "adaptiveFormats[0].pot",
        "adaptiveFormats[0].signatureCipher",
        "adaptiveFormats[0].sp",
        "formats[0].n",
        "formats[0].url",
    ];
    assert_eq!(scan_denied_fields(&payload), esperados);
    let report = DescriptorValidator::default().validate_payload(&payload);
    assert_eq!(report.denied_fields, esperados);
    assert_eq!(report.descriptors.len(), 2);
    assert!(report
        .reasons
        .iter()
        .any(|r| r == "denylist(field=formats[0].url)"));
    let salida = serde_json::to_value(&report).expect("serializa");
    assert!(salida.get("url").is_none());
    assert!(salida.get("signatureCipher").is_none());
}

#[test]
fn clasificador_audio_video_por_prefijo_y_presencia_de_pistas() {
    let c = FormatClassifier::new();
    let audio = Format {
        mime_type: Some("audio/mp4".to_string()),
        ..Default::default()
    };
    let video = Format {
        mime_type: Some("video/webm".to_string()),
        ..Default::default()
    };
    let ambas = Format {
        mime_type: Some("video/mp4".to_string()),
        audio_channels: Some(2),
        ..Default::default()
    };
    let indicios = Format {
        audio_quality: Some("propia".to_string()),
        width: Some(640),
        ..Default::default()
    };
    let sin_pistas = Format::default();

    assert_eq!(c.classify(&audio), FormatClass::Audio);
    assert_eq!(c.classify(&video), FormatClass::Video);
    assert_eq!(c.classify(&ambas), FormatClass::AudioVideo);
    assert_eq!(c.classify(&indicios), FormatClass::AudioVideo);
    assert_eq!(c.classify(&sin_pistas), FormatClass::Unknown);
    assert_eq!(
        c.tracks(&ambas),
        TrackPresence {
            audio: true,
            video: true
        }
    );
    assert_eq!(
        c.tracks(&audio),
        TrackPresence {
            audio: true,
            video: false
        }
    );

    let data = streaming();
    assert_eq!(c.classify(&data.formats[0]), FormatClass::AudioVideo);
    assert_eq!(c.classify(&data.formats[1]), FormatClass::Audio);
    assert_eq!(c.classify(&data.formats[2]), FormatClass::Unknown);
}

#[test]
fn puerto_noop_devuelve_unknown_y_lista_vacia() {
    let port = NoOpQualityCatalog;
    assert_eq!(port.catalog(), FormatCatalog::Unknown);
    assert!(port.options().is_empty());

    let seleccion = QualityPolicy::default().select(&port);
    assert_eq!(seleccion.catalog, FormatCatalog::Unknown);
    assert!(seleccion.options.is_empty());
    assert_eq!(seleccion.reasons, vec!["unknown(catalog)".to_string()]);

    // Catálogo ausente: aun con descriptores presentes, `0` opciones expuestas.
    let memoria = MemoryQualityCatalog::new(FormatCatalog::Unknown, streaming().all());
    assert!(!memoria.options().is_empty());
    let seleccion = QualityPolicy::default().select(&memoria);
    assert_eq!(seleccion.catalog, FormatCatalog::Unknown);
    assert!(seleccion.options.is_empty());
}

#[test]
fn quality_policy_orden_estable_ante_igualdad_y_respeta_denylist() {
    let mut formatos = streaming().all();
    formatos.push(Format {
        id: Some("fmt-sin-bitrate".to_string()),
        mime_type: Some("audio/mp4".to_string()),
        origin: Some("fixture:sintetico".to_string()),
        catalog: FormatCatalog::Local,
        ..Default::default()
    });
    let opciones: Vec<QualityOption> = formatos
        .iter()
        .filter_map(QualityOption::from_format)
        .collect();
    assert_eq!(opciones.len(), 5);

    let policy = QualityPolicy::new(&["fmt-solo-audio"]);
    let ordenado = policy.rank(opciones.clone());
    assert_eq!(ordenado.len(), 4);
    assert!(ordenado.iter().all(|o| policy.allows(&o.id)));
    assert_eq!(
        ordenado.iter().map(|o| o.id.as_str()).collect::<Vec<_>>(),
        vec!["adp-video-a", "fmt-mux-a", "fmt-mux-a", "fmt-sin-bitrate"]
    );
    assert_eq!(ordenado[0].bitrate, Some(256000));
    assert_eq!(ordenado[1].bitrate, Some(256000));
    assert_eq!(ordenado[2].bitrate, Some(64000));
    assert_eq!(ordenado[3].bitrate, None);
    assert_eq!(ordenado[0].class, FormatClass::Video);
    assert_eq!(ordenado[1].class, FormatClass::AudioVideo);

    // Mismo resultado con el orden de entrada alterado.
    let mut permutadas = opciones.clone();
    permutadas.reverse();
    permutadas.swap(0, 1);
    assert_eq!(policy.rank(permutadas), ordenado);
    assert_eq!(policy.rank(opciones), ordenado);

    let port = MemoryQualityCatalog::new(FormatCatalog::Local, formatos);
    let seleccion = policy.select(&port);
    assert_eq!(seleccion.catalog, FormatCatalog::Local);
    assert_eq!(seleccion.options, ordenado);
    assert!(seleccion.reasons.is_empty());
}

#[test]
fn roundtrip_conserva_anotaciones_y_procedencia() {
    let f = streaming().formats[1].clone();
    let d = FormatDescriptor::from_format(&f);
    assert_eq!(d.origin.as_deref(), Some("fixture:sintetico"));
    assert!(!d.unknown.is_empty());

    let json = serde_json::to_value(&d).expect("serializa");
    assert_eq!(
        json.get("x-unknown"),
        Some(&serde_json::to_value(&d.unknown).expect("anotaciones"))
    );
    let vuelta: FormatDescriptor = serde_json::from_value(json).expect("deserializa");
    assert_eq!(vuelta, d);

    let opcion = QualityOption::from_format(&f).expect("opción");
    let json = serde_json::to_value(&opcion).expect("serializa");
    assert_eq!(
        json.get("origin"),
        Some(&Value::String("fixture:sintetico".to_string()))
    );
    let vuelta: QualityOption = serde_json::from_value(json).expect("deserializa");
    assert_eq!(vuelta, opcion);
    assert_eq!(vuelta.origin, opcion.origin);
}

// --- Guarda estática anti-fabricación ---------------------------------------
//
// Falla si el módulo o este fixture contienen asignaciones de identificador
// numérico a resolución/bitrate/codec, o una tabla de correspondencias. Las
// palabras clave se ensamblan en fragmentos para que la guarda no se detecte
// a sí misma. Los valores `pending` de la investigación no se copian aquí.

const MODULE_SRC: &str = include_str!("../src/media_format.rs");
const TESTS_SRC: &str = include_str!("media_format.rs");

fn keywords() -> Vec<String> {
    vec![
        ["it", "ag"].concat(),
        ["qual", "ity"].concat(),
        ["bit", "rate"].concat(),
        ["co", "dec"].concat(),
        ["kb", "ps"].concat(),
        ["res", "olucion"].concat(),
        ["cal", "idad"].concat(),
    ]
}

fn numeric_binding(line: &str, id_word: &str) -> bool {
    let mut from = 0;
    while let Some(pos) = line[from..].find(id_word) {
        let start = from + pos + id_word.len();
        let tail: String = line[start..].chars().take(24).collect();
        let trimmed = tail.trim_start_matches(|c: char| {
            matches!(
                c,
                '"' | '\''
                    | ' '
                    | '='
                    | ':'
                    | '>'
                    | '-'
                    | '→'
                    | ','
                    | '('
                    | ')'
                    | '`'
                    | '['
                    | ']'
                    | '}'
            )
        });
        if trimmed.starts_with(|c: char| c.is_ascii_digit()) {
            return true;
        }
        from = start;
    }
    false
}

fn mapping_literal(line: &str, quality_words: &[String]) -> bool {
    let arrow = line.contains("=>") || line.contains("->") || line.contains('→');
    if !arrow {
        return false;
    }
    let digits = line.chars().any(|c| c.is_ascii_digit());
    digits && quality_words.iter().any(|w| line.contains(w))
}

fn table_declaration(line: &str, id_word: &str, quality_words: &[String]) -> bool {
    if !line.contains(id_word) {
        return false;
    }
    let structured = line.chars().any(|c| c.is_ascii_digit())
        || line.contains("=>")
        || line.contains("->")
        || line.contains('→');
    structured && quality_words.iter().any(|w| line.contains(w))
}

fn quoted_number(line: &str) -> bool {
    let bytes = line.as_bytes();
    let mut i = 0;
    while i < bytes.len() {
        if bytes[i] == b'"' {
            let mut j = i + 1;
            while j < bytes.len() && bytes[j].is_ascii_digit() {
                j += 1;
            }
            if j > i + 1 && j < bytes.len() && bytes[j] == b'"' {
                return true;
            }
            i = j;
        } else {
            i += 1;
        }
    }
    false
}

fn numeric_id_quality_pair(line: &str, quality_words: &[String]) -> bool {
    quoted_number(line) && quality_words.iter().any(|w| line.contains(w))
}

#[test]
fn guarda_estatica_antifabricacion_sin_tabla_de_correspondencias() {
    let words = keywords();
    let id_word = &words[0];
    let quality_words = &words[1..];
    for (name, src) in [
        ("src/media_format.rs", MODULE_SRC),
        ("tests/media_format.rs", TESTS_SRC),
    ] {
        for (line_no, line) in src.lines().enumerate() {
            let lower = line.to_ascii_lowercase();
            assert!(
                !numeric_binding(&lower, id_word),
                "{name}:{}: asignación numérica prohibida",
                line_no + 1
            );
            assert!(
                !mapping_literal(&lower, quality_words),
                "{name}:{}: literal de correspondencia prohibido",
                line_no + 1
            );
            assert!(
                !table_declaration(&lower, id_word, quality_words),
                "{name}:{}: tabla de correspondencias prohibida",
                line_no + 1
            );
            assert!(
                !numeric_id_quality_pair(&lower, quality_words),
                "{name}:{}: par identificador/calidad prohibido",
                line_no + 1
            );
        }
    }
}
