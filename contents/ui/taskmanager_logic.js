.pragma library

var VALID_METRICS = ["cpu", "ram", "disk_space", "gpu", "net", "swap"]
var DEFAULT_METRICS = ["cpu", "ram", "disk_space", "gpu"]

var DEFAULT_CONFIG_TOML = [
    "# M3 Expressive Monitor — конфигурация",
    "# Изменения подхватываются автоматически после сохранения файла.",
    "",
    "# Доступные цвета (color):",
    '#   "Rose"      — розовый (#E85D75, hue 0.96)',
    '#   "Tangerine" — мандариновый (#E67347, hue 0.05)',
    '#   "Amber"     — янтарный (#D99B26, hue 0.11)',
    '#   "Matcha"    — матча / зелёный (#5FA352, hue 0.34)',
    '#   "Teal"      — бирюзовый (#2A9D8F, hue 0.49)',
    '#   "Cobalt"    — кобальт / синий (#4A7CF7, hue 0.61)',
    '#   "Violet"    — фиолетовый (#8C63E6, hue 0.75)',
    '#   "Berry"     — ягодный (#C955B0, hue 0.87)',
    "# Также можно указать произвольный оттенок числом 0.0..1.0 (seedHue).",
    'color = "Violet"',
    "",
    "# Какие метрики показывать и в каком порядке.",
    '# Доступно: "cpu", "ram", "disk_space", "gpu", "net", "swap"',
    'metrics = ["cpu", "ram", "disk_space", "gpu"]',
    "",
    '# Устройство GPU: "all", "gpu0", "gpu1", ...',
    'gpu_device = "all"',
    "",
    '# Диск/раздел для disk_space: "all" или ID сенсора',
    'disk_device = "all"',
    "",
    "# Показывать температуру CPU на карточке (если датчик доступен)",
    "show_cpu_temp = true",
    ""
].join("\n")

function clampHue(h) {
    if (typeof h === "number") {
        return isFinite(h) ? Math.max(0, Math.min(1, h)) : 0.75
    }
    if (typeof h === "string" && h.trim().length > 0) {
        const parsed = Number(h)
        if (isFinite(parsed)) return Math.max(0, Math.min(1, parsed))
    }
    return 0.75
}

function normalizeCpu(raw, max) {
    const r = Number(raw)
    if (!isFinite(r) || r <= 0) return 0
    const m = Number(max)
    const pct = (isFinite(m) && m > 0) ? (r / m) * 100 : r
    return Math.max(0, Math.min(100, pct))
}

function toBytes(value, unit) {
    const n = Number(value)
    if (!isFinite(n) || n <= 0) return 0
    const u = Number(unit)
    // KSysGuard::Unit byte (100..105) and byte-rate (200..205) ranges
    if (isFinite(u) && u >= 100 && u <= 105) {
        return n * Math.pow(1024, u - 100)
    }
    if (isFinite(u) && u >= 200 && u <= 205) {
        return n * Math.pow(1024, u - 200)
    }
    return n
}

function formatBytes(bytes) {
    const b = Number(bytes)
    if (!isFinite(b) || b <= 0) return "0 Б"
    const units = ["Б", "КБ", "МБ", "ГБ", "ТБ"]
    let idx = 0
    let val = b
    while (val >= 1024 && idx < units.length - 1) {
        val /= 1024
        idx++
    }
    if (idx <= 1 || val >= 100) {
        return Math.round(val) + " " + units[idx]
    }
    const rounded = Math.round(val * 10) / 10
    return (rounded >= 100 ? Math.round(rounded) : rounded.toFixed(1)) + " " + units[idx]
}

function formatCompactPair(usedBytes, totalBytes) {
    const total = Number(totalBytes)
    if (!isFinite(total) || total <= 0) return "…"
    const used = Math.max(0, Number(usedBytes) || 0)
    const units = ["Б", "КБ", "МБ", "ГБ", "ТБ"]
    let idx = 0
    let tVal = total
    while (tVal >= 1024 && idx < units.length - 1) {
        tVal /= 1024
        idx++
    }
    const uVal = used / Math.pow(1024, idx)
    function fmt(v) {
        if (idx <= 1 || v >= 10) return String(Math.round(v))
        const rounded = Math.round(v * 10) / 10
        return rounded >= 10 ? String(Math.round(rounded)) : rounded.toFixed(1)
    }
    return fmt(uVal) + "/" + fmt(tVal) + " " + units[idx]
}

function formatRate(bytesPerSec) {
    return formatBytes(bytesPerSec) + "/с"
}

function logActivityRatio(bytesPerSec, refMaxBytes) {
    const v = Number(bytesPerSec)
    if (!isFinite(v) || v <= 0) return 0
    const refMax = (typeof refMaxBytes === "number" && isFinite(refMaxBytes) && refMaxBytes > 0)
        ? refMaxBytes
        : 500 * 1024 * 1024
    return Math.max(0, Math.min(1, Math.log10(1 + v / 1024) / Math.log10(1 + refMax / 1024)))
}

function sanitizeDeviceId(val) {
    if (typeof val !== "string") return "all"
    const s = val.trim()
    if (s.length === 0 || s.length > 64 || s.indexOf("..") !== -1) return "all"
    return /^[a-zA-Z0-9._-]+$/.test(s) ? s : "all"
}

// KSystemStats can use a volume label as the disk sensor's path segment.
function sanitizeDiskDeviceId(val) {
    if (typeof val !== "string") return "all"
    const s = val.trim()
    if (!s || s === "." || s === ".." || /[/\\\x00-\x1f\x7f]/.test(s)) return "all"
    return s
}

function resolveColorHue(val, swatches) {
    if (typeof val === "number") return clampHue(val)
    if (typeof val === "string") {
        const trimmed = val.trim()
        const lower = trimmed.toLowerCase()
        if (Array.isArray(swatches)) {
            for (let i = 0; i < swatches.length; i++) {
                if (String(swatches[i].name || "").toLowerCase() === lower) {
                    return clampHue(swatches[i].hue)
                }
            }
        }
        if (trimmed.length > 0 && isFinite(Number(trimmed))) {
            return clampHue(Number(trimmed))
        }
    }
    return 0.75
}

function formatColorTomlValue(hue, swatches) {
    const h = clampHue(hue)
    if (Array.isArray(swatches)) {
        for (let i = 0; i < swatches.length; i++) {
            if (Math.abs(h - Number(swatches[i].hue)) < 0.02) {
                return '"' + swatches[i].name + '"'
            }
        }
    }
    return h.toFixed(2)
}

function parseToml(rawText) {
    const src = String(rawText || "").replace(/\r\n?/g, "\n")
    const len = src.length
    let pos = 0
    let line = 1

    function fail(errLine, msg) {
        return { ok: false, error: "строка " + errLine + ": " + msg }
    }

    function skipSpaces() {
        while (pos < len && (src[pos] === " " || src[pos] === "\t")) pos++
    }

    function skipWhitespaceAndComments() {
        while (pos < len) {
            const ch = src[pos]
            if (ch === " " || ch === "\t") {
                pos++
            } else if (ch === "\n") {
                pos++
                line++
            } else if (ch === "#") {
                while (pos < len && src[pos] !== "\n") pos++
            } else {
                break
            }
        }
    }

    function consumeToEol() {
        skipSpaces()
        if (pos < len && src[pos] === "#") {
            while (pos < len && src[pos] !== "\n") pos++
        }
        if (pos >= len) return true
        if (src[pos] === "\n") {
            pos++
            line++
            return true
        }
        return false
    }

    function parseBasicString() {
        const startLine = line
        pos++ // skip opening '"'
        let out = ""
        while (pos < len) {
            const ch = src[pos]
            if (ch === '"') {
                pos++
                return { ok: true, value: out }
            }
            if (ch === "\n") return fail(startLine, "незакрытая строка")
            if (ch === "\\") {
                pos++
                if (pos >= len || src[pos] === "\n") return fail(startLine, "незакрытая строка")
                const esc = src[pos++]
                if (esc === '"') out += '"'
                else if (esc === "\\") out += "\\"
                else if (esc === "n") out += "\n"
                else if (esc === "t") out += "\t"
                else if (esc === "r") out += "\r"
                else return fail(startLine, "неизвестный escape '\\" + esc + "'")
            } else {
                out += ch
                pos++
            }
        }
        return fail(startLine, "незакрытая строка")
    }

    function parseLiteralString() {
        const startLine = line
        pos++ // skip opening "'"
        let out = ""
        while (pos < len) {
            const ch = src[pos]
            if (ch === "'") {
                pos++
                return { ok: true, value: out }
            }
            if (ch === "\n") return fail(startLine, "незакрытая строка")
            out += ch
            pos++
        }
        return fail(startLine, "незакрытая строка")
    }

    function parseArray() {
        const startLine = line
        pos++ // skip '['
        const arr = []
        while (true) {
            skipWhitespaceAndComments()
            if (pos >= len) return fail(startLine, "незакрытый массив")
            if (src[pos] === "]") {
                pos++
                return { ok: true, value: arr }
            }
            const item = parseValue()
            if (!item.ok) return item
            arr.push(item.value)
            skipWhitespaceAndComments()
            if (pos >= len) return fail(startLine, "незакрытый массив")
            if (src[pos] === ",") {
                pos++
                continue
            }
            if (src[pos] === "]") {
                pos++
                return { ok: true, value: arr }
            }
            return fail(line, "ожидалась запятая или ']'")
        }
    }

    function parseValue() {
        if (pos >= len) return fail(line, "отсутствует значение")
        const ch = src[pos]
        if (ch === '"') return parseBasicString()
        if (ch === "'") return parseLiteralString()
        if (ch === "[") return parseArray()

        const start = pos
        while (pos < len) {
            const c = src[pos]
            if (c === " " || c === "\t" || c === "\n" || c === "," || c === "]" || c === "#") break
            pos++
        }
        const tok = src.slice(start, pos)
        if (tok === "true") return { ok: true, value: true }
        if (tok === "false") return { ok: true, value: false }
        if (/^[+-]?\d+(?:_\d+)*(?:\.\d+(?:_\d+)*)?$/.test(tok)) {
            const num = Number(tok.replace(/_/g, ""))
            if (isFinite(num)) return { ok: true, value: num }
        }
        return fail(line, "некорректное значение '" + tok + "'")
    }

    const data = {}
    while (true) {
        skipWhitespaceAndComments()
        if (pos >= len) break

        const lineStart = line
        if (src[pos] === "[") {
            pos++
            const secStart = pos
            while (pos < len && src[pos] !== "]" && src[pos] !== "\n") pos++
            if (pos >= len || src[pos] !== "]") return fail(lineStart, "незакрытая секция [...]")
            const secName = src.slice(secStart, pos).trim()
            if (!secName.length) return fail(lineStart, "пустое имя секции")
            pos++
            if (!consumeToEol()) return fail(lineStart, "лишние символы после заголовка секции")
            continue
        }

        let key = ""
        if (src[pos] === '"') {
            const kRes = parseBasicString()
            if (!kRes.ok) return kRes
            key = kRes.value
        } else if (src[pos] === "'") {
            const kRes = parseLiteralString()
            if (!kRes.ok) return kRes
            key = kRes.value
        } else {
            const kStart = pos
            while (pos < len && /[A-Za-z0-9_-]/.test(src[pos])) pos++
            key = src.slice(kStart, pos)
        }
        if (!key.length) return fail(lineStart, "ожидался ключ")

        skipSpaces()
        if (pos >= len || src[pos] !== "=") {
            return fail(lineStart, "ожидался '=' после ключа '" + key + "'")
        }
        pos++ // skip '='
        skipSpaces()
        if (pos >= len || src[pos] === "\n" || src[pos] === "#") {
            return fail(lineStart, "отсутствует значение для '" + key + "'")
        }

        const valRes = parseValue()
        if (!valRes.ok) return valRes
        if (!consumeToEol()) {
            return fail(lineStart, "лишние символы после значения '" + key + "'")
        }
        data[key] = valRes.value
    }

    return { ok: true, data: data }
}

function resolveConfig(data, swatches) {
    const d = data || {}
    const seedHue = resolveColorHue(d.color, swatches)

    let metrics
    if (Array.isArray(d.metrics)) {
        metrics = []
        const seen = Object.create(null)
        for (let i = 0; i < d.metrics.length; i++) {
            const m = String(d.metrics[i] || "").trim().toLowerCase()
            if (VALID_METRICS.indexOf(m) !== -1 && !seen[m]) {
                seen[m] = true
                metrics.push(m)
            }
        }
    } else {
        metrics = DEFAULT_METRICS.slice()
    }

    const gpuDevice = sanitizeDeviceId(d.gpu_device)
    const diskDevice = sanitizeDiskDeviceId(d.disk_device)
    const showCpuTemp = d.show_cpu_temp === undefined ? true : Boolean(d.show_cpu_temp)

    return {
        seedHue: seedHue,
        metrics: metrics,
        gpuDevice: gpuDevice,
        diskDevice: diskDevice,
        showCpuTemp: showCpuTemp
    }
}

function patchTomlKey(rawText, key, formattedLiteral) {
    const base = (typeof rawText === "string" && rawText.trim().length > 0)
        ? rawText.replace(/\r\n?/g, "\n")
        : DEFAULT_CONFIG_TOML
    const lines = base.split("\n")

    for (let i = 0; i < lines.length; i++) {
        const m = lines[i].match(/^(\s*)([A-Za-z0-9_-]+)(\s*=\s*)(.*)$/)
        if (!m || m[2] !== key) continue

        const rest = m[4]
        let inDouble = false
        let inSingle = false
        let commentStart = -1
        for (let j = 0; j < rest.length; j++) {
            const ch = rest[j]
            if (inDouble) {
                if (ch === "\\") { j++; continue }
                if (ch === '"') inDouble = false
            } else if (inSingle) {
                if (ch === "'") inSingle = false
            } else {
                if (ch === '"') inDouble = true
                else if (ch === "'") inSingle = true
                else if (ch === "#") { commentStart = j; break }
            }
        }

        if (commentStart !== -1) {
            const beforeHash = rest.slice(0, commentStart)
            const wsMatch = beforeHash.match(/(\s*)$/)
            const gap = (wsMatch && wsMatch[1].length > 0) ? wsMatch[1] : " "
            const comment = rest.slice(commentStart)
            lines[i] = m[1] + m[2] + m[3] + formattedLiteral + gap + comment
        } else {
            lines[i] = m[1] + m[2] + m[3] + formattedLiteral
        }
        return lines.join("\n")
    }

    const prefix = base.endsWith("\n") ? base : (base + "\n")
    return prefix + key + " = " + formattedLiteral + "\n"
}
