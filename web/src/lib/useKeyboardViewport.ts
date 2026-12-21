import { useEffect } from 'react'

/**
 * iPhone Safari doesn't shrink the page when the keyboard opens: it slides the whole page up,
 * so the top bar scrolls away and the composer floats mid-screen. We size the chat to the
 * *visible* area instead (visualViewport) and follow it when Safari scrolls it.
 * Sets --vvh (visible height) and --vvt (how far it is scrolled down) on <html>.
 */
export function useKeyboardViewport() {
  useEffect(() => {
    const vv = window.visualViewport
    if (!vv) return
    const root = document.documentElement
    let frame = 0
    const update = () => {
      cancelAnimationFrame(frame)
      frame = requestAnimationFrame(() => {
        root.style.setProperty('--vvh', `${Math.round(vv.height)}px`)
        root.style.setProperty('--vvt', `${Math.max(0, Math.round(vv.offsetTop))}px`)
      })
    }
    update()
    vv.addEventListener('resize', update)
    vv.addEventListener('scroll', update)
    return () => {
      cancelAnimationFrame(frame)
      vv.removeEventListener('resize', update)
      vv.removeEventListener('scroll', update)
      root.style.removeProperty('--vvh')
      root.style.removeProperty('--vvt')
    }
  }, [])
}
