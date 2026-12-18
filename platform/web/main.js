// Soluna Playground web shell.
//
// Plain ES module, no bundler: fetch game/manifest.json, pull every game file
// into the emscripten MEMFS in preRun and start the prebuilt wasm runtime.
// Serving needs the pthread isolation headers (see _headers / serve-offline.py).

const canvas = document.getElementById('canvas')
const loading = document.getElementById('loading')
const fill = document.getElementById('ld-fill')
const stage = document.getElementById('ld-stage')
const count = document.getElementById('ld-count')
const statusBox = document.getElementById('status')

const base = new URL('./', import.meta.url)

function setProgress(done, total, text) {
  fill.style.width = `${total > 0 ? Math.min(100, (done / total) * 100) : 0}%`
  count.textContent = `${done} / ${total}`
  if (text) {
    stage.textContent = text
  }
}

let loadingDone = false
function finishLoading() {
  if (loadingDone) {
    return
  }
  loadingDone = true
  loading.classList.add('is-hidden')
  window.setTimeout(() => loading.remove(), 400)
}

function fail(message) {
  console.error(message)
  loadingDone = true
  loading.remove()
  statusBox.hidden = false
  statusBox.textContent = String(message)
}

function ensureDir(FS, dir) {
  let current = ''
  for (const part of dir.split('/').filter(Boolean)) {
    current += `/${part}`
    try {
      FS.mkdir(current)
    }
    catch {
      // directory already exists
    }
  }
}

function writeFiles(FS, files) {
  for (const [path, data] of files) {
    const slash = path.lastIndexOf('/')
    if (slash > 0) {
      ensureDir(FS, path.slice(0, slash))
    }
    FS.writeFile(`/${path}`, data, { canOwn: true })
  }
}

const wheelStepPixels = 48
let wheelX = 0
let wheelY = 0

// The runtime truncates fractional wheel steps before sending them to Lua.
// Accumulate pixel-mode events until the canvas can receive a whole step.
function accumulateWheelSteps(event) {
  if (event.deltaMode !== WheelEvent.DOM_DELTA_PIXEL) {
    return
  }
  event.preventDefault()
  event.stopImmediatePropagation()
  wheelX += event.deltaX
  wheelY += event.deltaY
  const stepX = Math.trunc(wheelX / wheelStepPixels)
  const stepY = Math.trunc(wheelY / wheelStepPixels)
  wheelX -= stepX * wheelStepPixels
  wheelY -= stepY * wheelStepPixels
  if (stepX === 0 && stepY === 0) {
    return
  }
  canvas.dispatchEvent(new WheelEvent('wheel', {
    deltaMode: WheelEvent.DOM_DELTA_LINE,
    deltaX: stepX,
    deltaY: stepY,
    clientX: event.clientX,
    clientY: event.clientY,
    altKey: event.altKey,
    ctrlKey: event.ctrlKey,
    metaKey: event.metaKey,
    shiftKey: event.shiftKey,
  }))
}

async function fetchBuffer(url, label) {
  const response = await fetch(url)
  if (!response.ok) {
    throw new Error(`${label}: HTTP ${response.status}`)
  }
  return new Uint8Array(await response.arrayBuffer())
}

async function main() {
  if (!window.crossOriginIsolated) {
    fail('缺少跨源隔离响应头（COOP/COEP），无法启用 SharedArrayBuffer 线程。\n请使用离线包自带的 serve.py，或在托管端配置 _headers 里的响应头。')
    return
  }

  const manifestResponse = await fetch(new URL('game/manifest.json', base))
  if (!manifestResponse.ok) {
    throw new Error(`game/manifest.json: HTTP ${manifestResponse.status}`)
  }
  const manifest = await manifestResponse.json()
  const names = manifest.files
  const total = names.length
  let done = 0
  setProgress(0, total, '正在读取清单…')

  const files = new Map()
  await Promise.all(names.map(async (name) => {
    const data = await fetchBuffer(new URL(`game/${name}`, base), name)
    files.set(name, data)
    done += 1
    setProgress(done, total, `正在下载 ${name}`)
  }))

  setProgress(total, total, '正在启动 Soluna…')
  const runtimeBase = new URL(manifest.runtimePath || 'runtime/', base)
  const runtimeUrl = new URL('soluna.js', runtimeBase).href
  const runtime = await import(runtimeUrl)
  const createApp = runtime.default
  if (typeof createApp !== 'function') {
    throw new TypeError('soluna.js 没有导出 createApp')
  }

  canvas.tabIndex = 0
  canvas.addEventListener('pointerdown', () => canvas.focus())
  canvas.addEventListener('wheel', accumulateWheelSteps, { capture: true, passive: false })

  await createApp({
    arguments: ['main.game', 'cpath=/bin/wasm/?.wasm'],
    canvas,
    ENV: {},
    locateFile: path => new URL(path, runtimeBase).href,
    print: (text) => {
      const line = String(text)
      console.log('[lua]', line)
      if (line.includes('( render ) startup 9')) {
        finishLoading()
      }
    },
    printErr: (text) => {
      const line = String(text)
      console.warn('[lua]', line)
      if (line.includes('Init fatal :')) {
        fail(`启动失败：${line}`)
      }
    },
    onAbort: (reason) => fail(`运行时中止：${reason}`),
    onExit: (code) => fail(`Soluna 已退出（${code}）。刷新页面可重新开始。`),
    preRun: [
      (module) => {
        writeFiles(module.FS, files)
      },
    ],
  })
  canvas.focus()
}

main().catch((error) => {
  fail(`启动失败：${error instanceof Error ? error.message : String(error)}\n按 F5 重新加载。`)
})
