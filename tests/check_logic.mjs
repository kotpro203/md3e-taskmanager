import assert from "node:assert/strict"
import fs from "node:fs"
import vm from "node:vm"

const src = fs.readFileSync(new URL("../contents/ui/taskmanager_logic.js", import.meta.url), "utf8")
    .replace(/^\.pragma library\s*\n/, "")
const ctx = {}
vm.runInNewContext(src, ctx)

const swatches = [
    { name: "Rose", hue: 0.96 },
    { name: "Tangerine", hue: 0.05 },
    { name: "Amber", hue: 0.11 },
    { name: "Matcha", hue: 0.34 },
    { name: "Teal", hue: 0.49 },
    { name: "Cobalt", hue: 0.61 },
    { name: "Violet", hue: 0.75 },
    { name: "Berry", hue: 0.87 }
]

// clampHue
assert.equal(ctx.clampHue(0.49), 0.49)
assert.equal(ctx.clampHue(-0.2), 0)
assert.equal(ctx.clampHue(1.8), 1)
assert.equal(ctx.clampHue(NaN), 0.75)
assert.equal(ctx.clampHue(undefined), 0.75)
assert.equal(ctx.clampHue("bad"), 0.75)

// normalizeCpu
assert.ok(Math.abs(ctx.normalizeCpu(100, 1200) - (100 / 12)) < 1e-9)
assert.equal(ctx.normalizeCpu(35, 0), 35)
assert.equal(ctx.normalizeCpu(150, 100), 100)
assert.equal(ctx.normalizeCpu(-5, 100), 0)
assert.equal(ctx.normalizeCpu(NaN, 100), 0)

// toBytes (UnitByte 100..103 & UnitByteRate 200..202)
assert.equal(ctx.toBytes(512, 100), 512)
assert.equal(ctx.toBytes(10, 101), 10 * 1024)
assert.equal(ctx.toBytes(2, 102), 2 * 1024 * 1024)
assert.equal(ctx.toBytes(1.5, 103), 1.5 * 1024 * 1024 * 1024)
assert.equal(ctx.toBytes(512, 200), 512)
assert.equal(ctx.toBytes(10, 201), 10 * 1024)
assert.equal(ctx.toBytes(2, 202), 2 * 1024 * 1024)
assert.equal(ctx.toBytes(256, 0), 256)
assert.equal(ctx.toBytes(-10, 101), 0)
assert.equal(ctx.toBytes(NaN, 101), 0)

// formatBytes, formatCompactPair & formatRate
assert.equal(ctx.formatBytes(0), "0 Б")
assert.equal(ctx.formatBytes(512 * 1024), "512 КБ")
assert.equal(ctx.formatBytes(12.5 * 1024 * 1024), "12.5 МБ")
assert.equal(ctx.formatBytes(245 * 1024 * 1024), "245 МБ")
assert.equal(ctx.formatBytes(1.4 * 1024 * 1024 * 1024), "1.4 ГБ")
assert.equal(ctx.formatBytes(1.2 * 1024 * 1024 * 1024 * 1024), "1.2 ТБ")

assert.equal(ctx.formatCompactPair(0, 0), "…")
assert.equal(ctx.formatCompactPair(8.2 * 1024 ** 3, 31.2 * 1024 ** 3), "8.2/31 ГБ")
assert.equal(ctx.formatCompactPair(1.0 * 1024 ** 3, 8.0 * 1024 ** 3), "1.0/8.0 ГБ")
assert.equal(ctx.formatCompactPair(331 * 1024 ** 3, 937 * 1024 ** 3), "331/937 ГБ")
assert.equal(ctx.formatCompactPair(512 * 1024, 1024 * 1024), "0.5/1.0 МБ")

assert.equal(ctx.formatRate(0), "0 Б/с")
assert.equal(ctx.formatRate(512 * 1024), "512 КБ/с")
assert.equal(ctx.formatRate(12.5 * 1024 * 1024), "12.5 МБ/с")

// logActivityRatio
assert.equal(ctx.logActivityRatio(0, 500 * 1024 * 1024), 0)
assert.equal(ctx.logActivityRatio(-10, 500 * 1024 * 1024), 0)
assert.ok(ctx.logActivityRatio(1024 * 1024, 500 * 1024 * 1024) > 0)
assert.ok(ctx.logActivityRatio(1024 * 1024, 500 * 1024 * 1024) < 1)
assert.equal(ctx.logActivityRatio(500 * 1024 * 1024, 500 * 1024 * 1024), 1)
assert.equal(ctx.logActivityRatio(900 * 1024 * 1024, 500 * 1024 * 1024), 1)

// parseToml on DEFAULT_CONFIG_TOML
const defParsed = ctx.parseToml(ctx.DEFAULT_CONFIG_TOML)
assert.equal(defParsed.ok, true)
assert.equal(defParsed.data.color, "Violet")
assert.deepEqual(Array.from(defParsed.data.metrics), ["cpu", "ram", "disk_space", "gpu"])
assert.equal(defParsed.data.gpu_device, "all")
assert.equal(defParsed.data.disk_device, "all")
assert.equal(defParsed.data.show_cpu_temp, true)

// parseToml edge cases + legacy keys tolerated cleanly
const customToml = [
    "[general] # section comment",
    'color = "Matcha" # inline comment',
    'sort = "cpu"',
    "show_all_users = false",
    "process_limit = 40",
    "label = 'a # b' # literal string with hash",
    'quoted_hash = "x # y"',
    "metrics = [",
    '  "cpu", # first',
    '  "gpu",',
    "  'net',",
    "] # end array"
].join("\n")
const customParsed = ctx.parseToml(customToml)
assert.equal(customParsed.ok, true)
assert.equal(customParsed.data.color, "Matcha")
assert.equal(customParsed.data.label, "a # b")
assert.equal(customParsed.data.quoted_hash, "x # y")
assert.deepEqual(Array.from(customParsed.data.metrics), ["cpu", "gpu", "net"])

// parseToml error cases
assert.equal(ctx.parseToml('color = "Violet\ngpu_device = "all"').ok, false)
assert.equal(ctx.parseToml('color "Violet"').ok, false)
assert.equal(ctx.parseToml('metrics = ["cpu",').ok, false)
assert.equal(ctx.parseToml('color = ').ok, false)

// resolveConfig
const resTeal = ctx.resolveConfig({
    color: "teal",
    sort: "mem",
    metrics: ["CPU", "disk_io", "bogus", "gpu", "cpu"],
    gpu_device: "gpu0",
    disk_device: "../bad",
    show_cpu_temp: false
}, swatches)
assert.equal(resTeal.seedHue, 0.49)
assert.deepEqual(Array.from(resTeal.metrics), ["cpu", "gpu"])
assert.equal(resTeal.gpuDevice, "gpu0")
assert.equal(resTeal.diskDevice, "all")
assert.equal(resTeal.showCpuTemp, false)
assert.equal(ctx.resolveConfig(ctx.parseToml('disk_device = "Диск данных"').data, swatches).diskDevice, "Диск данных")
assert.equal(ctx.resolveConfig({ disk_device: "backup..2026", gpu_device: "gpu .. 0" }, swatches).diskDevice, "backup..2026")
assert.equal(ctx.resolveConfig({ gpu_device: "gpu .. 0" }, swatches).gpuDevice, "all")
for (const invalidDisk of [".", "..", "disk/all", "volume\rname", "volume\x00name"]) {
    assert.equal(ctx.resolveConfig({ disk_device: invalidDisk }, swatches).diskDevice, "all")
}


const resNum = ctx.resolveConfig({ color: 0.5, metrics: [] }, swatches)
assert.equal(resNum.seedHue, 0.5)
assert.deepEqual(Array.from(resNum.metrics), [])
assert.equal(resNum.showCpuTemp, true)

// patchTomlKey preserves comments and inline comments, appends missing keys
const commentedToml = [
    "# top comment",
    'color = "Violet" # keep me',
    'gpu_device = "all"',
    ""
].join("\n")
const p1 = ctx.patchTomlKey(commentedToml, "color", '"Teal"')
assert.ok(p1.includes("# top comment"))
assert.ok(p1.includes('color = "Teal" # keep me'))
const p2 = ctx.patchTomlKey(p1, "show_cpu_temp", "false")
assert.ok(p2.endsWith("show_cpu_temp = false\n"))
const p2Parsed = ctx.parseToml(p2)
assert.equal(p2Parsed.ok, true)
assert.equal(p2Parsed.data.color, "Teal")
assert.equal(p2Parsed.data.show_cpu_temp, false)

console.log("taskmanager_logic.js: all checks passed")
