import { useEffect, useRef } from 'react'
import { lottieData } from '../lib/lottie'

type Anim = { destroy(): void }

/** Plays a Lottie file from /public. Loads lottie-web lazily. */
export function LottieView({ src, size, loop = true }: { src: string; size: number; loop?: boolean }) {
  const box = useRef<HTMLDivElement>(null)
  useEffect(() => {
    let anim: Anim | undefined
    let dead = false
    Promise.all([import('lottie-web/build/player/lottie_light'), lottieData(src)])
      .then(([mod, data]) => {
        if (dead || !box.current) return
        anim = mod.default.loadAnimation({ container: box.current, renderer: 'svg', loop, autoplay: true, animationData: data })
      })
      .catch(() => {})
    return () => {
      dead = true
      anim?.destroy()
    }
  }, [src, loop])
  return <div ref={box} style={{ width: size, height: size }} aria-hidden="true" />
}
