export type Mood = 'vui' | 'cuoi' | 'buon' | 'ngacnhien' | 'yeu' | 'ngu' | 'gian' | 'nhay'

/** The lo1234 muffin. `key` on mood makes it pop when the expression changes. */
export function Mascot({ mood = 'vui', size = 96, bob = false, className = '' }: { mood?: Mood; size?: number; bob?: boolean; className?: string }) {
  return (
    <img
      key={mood}
      src={`/mascot/${mood}.svg`}
      alt=""
      width={size}
      height={size}
      className={`mascot ${bob ? 'bob' : ''} ${className}`}
      draggable={false}
    />
  )
}
