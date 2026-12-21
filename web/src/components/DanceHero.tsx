import { useEffect, useRef, useState } from 'react'
import { lottieData } from '../lib/lottie'
import { Mascot } from './Mascot'

/** Landing dances (public/lottie). Each plays once, then another one is picked at random. */
export const DANCES = ['dance-moonwalk', 'dance-siuuu', 'dance-quay', 'dance-floss', 'dance-lac', 'cho']

type Anim = { destroy(): void; addEventListener(e: string, fn: () => void): void }
type LottieMod = { loadAnimation(o: object): Anim }

function nextDance(prev: string) {
  const pool = DANCES.filter((d) => d !== prev)
  return pool[Math.floor(Math.random() * pool.length)]
}

export function DanceHero({ size = 132, className = '' }: { size?: number; className?: string }) {
  const box = useRef<HTMLDivElement>(null)
  const [name, setName] = useState(() => DANCES[Math.floor(Math.random() * DANCES.length)])
  const [failed, setFailed] = useState(false)
  const still = typeof matchMedia !== 'undefined' && matchMedia('(prefers-reduced-motion: reduce)').matches

  useEffect(() => {
    if (still) return
    let anim: Anim | undefined
    let dead = false
    Promise.all([
      import('lottie-web/build/player/lottie_light') as Promise<{ default: LottieMod }>,
      lottieData(`/lottie/${name}.json`),
    ])
      .then(([mod, data]) => {
        if (dead || !box.current) return
        // The walk loop is short: play it twice before switching.
        anim = mod.default.loadAnimation({ container: box.current, renderer: 'svg', loop: name === 'cho' ? 1 : false, autoplay: true, animationData: data })
        anim.addEventListener('complete', () => setName((n) => nextDance(n)))
      })
      .catch(() => setFailed(true))
    return () => {
      dead = true
      anim?.destroy()
    }
  }, [name, still])

  if (still || failed) return <Mascot mood="vui" size={size} className={className} />
  return <div ref={box} className={`dance ${className}`} style={{ width: size, height: size }} aria-hidden="true" />
}
