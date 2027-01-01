// Prints one line per runtime npm package of the web interface for sources.tsv:
//   npm:<name>  <version>  <address of the package tarball>
// Development packages (build tools) are not part of the image and are skipped.
//
// Usage: node npm-sources.mjs package-lock.json
import { readFileSync } from 'node:fs'

const lock = JSON.parse(readFileSync(process.argv[2], 'utf8'))
const lines = []

for (const [path, pkg] of Object.entries(lock.packages || {})) {
  if (path === '' || pkg.dev || pkg.devOptional || pkg.link) continue
  const name = pkg.name || path.replace(/^.*node_modules\//, '')
  if (!pkg.version || !pkg.resolved) {
    console.error(`ERROR: no version or address for ${name} in the lock file`)
    process.exit(1)
  }
  lines.push(`npm:${name}\t${pkg.version}\t${pkg.resolved}`)
}

if (lines.length === 0) {
  console.error('ERROR: no runtime packages found in the lock file')
  process.exit(1)
}
console.log([...new Set(lines)].sort().join('\n'))
