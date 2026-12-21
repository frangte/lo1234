import { useEffect, useRef, useState } from 'react'
import { lottieData } from '../lib/lottie'
import { Mascot } from './Mascot'

/** The muffin walking and hopping while we look for a stranger (Lottie). Falls back to the still mascot. */
export function WaitWalk({ size = 150 }: { size?: number }) {
  const box = useRef<HTMLDivElement>(null)
  const [failed, setFailed] = useState(false)
  const still = typeof matchMedia !== 'undefined' && matchMedia('(prefers-reduced-motion: reduce)').matches

  useEffect(() => {
    if (still) return
    let anim: { destroy(): void } | undefined
    let dead = false
    Promise.all([import('lottie-web/build/player/lottie_light'), lottieData('/lottie/cho.json')])
      .then(([mod, data]) => {
        if (dead || !box.current) return
        anim = mod.default.loadAnimation({ container: box.current, renderer: 'svg', loop: true, autoplay: true, animationData: data })
      })
      .catch(() => setFailed(true))
    return () => {
      dead = true
      anim?.destroy()
    }
  }, [still])

  if (still || failed) return <Mascot mood="vui" size={size * 0.75} bob={!still} />
  return <div ref={box} className="wait-walk" style={{ width: size, height: size }} aria-hidden="true" />
}
