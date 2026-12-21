import lottie from 'lottie-web/build/player/lottie_light'

// All Lottie files are bundled into the app (src/assets/lottie), so playing one never makes a request.
const files = import.meta.glob<string>('../assets/lottie/*.json', { query: '?raw', import: 'default', eager: true })

const byName = new Map<string, string>()
for (const [path, text] of Object.entries(files)) byName.set(path.split('/').pop()!.replace(/\.json$/, ''), text)

/** Animation data for a Lottie name ("cho", "dance-quay") or an old-style path ("/lottie/cho.json"). */
export function lottieData(src: string): Promise<object> {
  const name = src.split('/').pop()!.replace(/\.json$/, '')
  const text = byName.get(name)
  if (!text) return Promise.reject(new Error(`no lottie ${name}`))
  // lottie-web mutates animationData in place, so each player gets its own parsed copy.
  return Promise.resolve(JSON.parse(text))
}

/** The Lottie player, bundled too (no extra chunk to download). Shaped like a dynamic import for the callers. */
export const lottiePlayer = () => Promise.resolve({ default: lottie })
