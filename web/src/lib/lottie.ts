// One fetch per Lottie file per page load.
const files = new Map<string, Promise<string>>()

export function lottieData(src: string): Promise<object> {
  let p = files.get(src)
  if (!p) {
    p = fetch(src).then((r) => {
      if (!r.ok) throw new Error(`${src}: ${r.status}`)
      return r.text()
    })
    p.catch(() => files.delete(src)) // a failed load can be retried
    files.set(src, p)
  }
  // lottie-web mutates animationData in place, so each player gets its own parsed copy.
  return p.then((t) => JSON.parse(t))
}
