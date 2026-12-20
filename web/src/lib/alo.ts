import { AloClient, configure } from '../../../shared/alo'
import { playSound } from './sound'

export * from '../../../shared/alo'

const env = import.meta.env.VITE_WS_URL as string | undefined
if (env) configure({ wsUrl: () => env })
configure({ onSound: playSound })

export const alo = new AloClient()
