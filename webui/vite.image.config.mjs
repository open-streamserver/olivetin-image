// Build configuration of the image: the configuration of the OliveTin frontend, plus a
// file with the license texts of all packages bundled into the web interface
// (dist/.vite/license.md, moved out of the web root by the Dockerfile).
import upstream from '../frontend/vite.config.mjs'

export default {
  ...upstream,
  build: {
    ...(upstream.build || {}),
    license: true
  }
}
