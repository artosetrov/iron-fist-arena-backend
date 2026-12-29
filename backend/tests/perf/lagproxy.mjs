// A TCP relay that holds every chunk for a fixed time in each direction.
// The benchmark's database is on the same machine as the server; production's
// is a network hop away, and it is that hop, paid once per query, that makes
// one query after another slower than queries side by side.
//
//   node tests/perf/lagproxy.mjs <listen> <target> <ms each way>
import net from 'node:net'

const [listen, target, lag] = process.argv.slice(2).map(Number)

const relay = (from, to) => {
  from.on('data', (chunk) => setTimeout(() => { if (!to.destroyed) to.write(chunk) }, lag))
  from.on('end', () => setTimeout(() => to.end(), lag))
  from.on('error', () => to.destroy())
}

net.createServer((client) => {
  const server = net.connect(target, '127.0.0.1')
  client.setNoDelay(true)
  server.setNoDelay(true)
  relay(client, server)
  relay(server, client)
}).listen(listen, '127.0.0.1', () => console.log(`lagproxy ${listen} -> ${target}, ${lag} ms each way`))
