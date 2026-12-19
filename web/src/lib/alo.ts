import { AloClient, configure } from '../../../shared/alo'

export * from '../../../shared/alo'

const env = import.meta.env.VITE_WS_URL as string | undefined
if (env) configure({ wsUrl: () => env })

export const alo = new AloClient()
