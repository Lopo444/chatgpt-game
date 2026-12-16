// Run from project root with Node 22+ and the pinned local GeoJSON.
import fs from 'node:fs'
import {createHash} from 'node:crypto'
import {deflateSync} from 'node:zlib'

const raw = fs.readFileSync(process.argv[2])
if (createHash('sha256').update(raw).digest('hex') !==
    '4caf607838c3cfd211a52edda259e315513390a717a11067c5eb280f766cfb78')
  throw Error('Expected Natural Earth v5.1.2 countries_lakes GeoJSON')
const {features} = JSON.parse(raw)
const countries = [{id:'', name:'Water', color:0}]
const polygons = []
for (const {geometry:g, properties:p} of features) {
  const code = countries.length
  countries.push({id:p.ADM0_A3.toLowerCase(), name:p.NAME_LONG, color:p.MAPCOLOR13})
  for (const rings of g.type === 'Polygon' ? [g.coordinates] : g.coordinates)
    polygons.push({rings,code})
}

// Even-odd scan conversion at pixel centers. All holes share the exterior's rows.
function raster(width) {
  const height = width/2, scale = width/360
  const pixels = new Uint16Array(width*height)
  for (const {rings,code} of polygons) {
    const rows = new Map()
    for (const ring of rings) for (let i=1;i<ring.length;i++) {
      const [a,b] = ring[i-1], [c,d] = ring[i]
      const y0=(90-b)*scale-.5, y1=(90-d)*scale-.5
      for (let y=Math.ceil(Math.min(y0,y1)); y<Math.max(y0,y1); y++) {
        if (!rows.has(y)) rows.set(y,[])
        rows.get(y).push(Math.ceil((180+a+(c-a)*(y-y0)/(y1-y0))*scale-.5))
      }
    }
    for (const [y,xs] of rows) {
      xs.sort((a,b)=>a-b)
      if (xs.length%2) throw Error('Open ring')
      for (let i=0;i<xs.length;i+=2) pixels.fill(code,y*width+xs[i],y*width+xs[i+1])
    }
  }
  return pixels
}

const index = {version:1,countries,tiles:{}}
const chunks = []
let offset = 0
for (let width=1024;width<=32768;width*=2) {
  const pixels = raster(width)
  const seen = new Set()
  for (let y=0;y<width/2;y+=256) for (let x=0;x<width;x+=256) {
    // One texel of overlap allows seamless shader outlines across tile edges.
    const tile = Buffer.alloc(258*258*2)
    let land = false
    for (let j=-1;j<=256;j++) {
      const row=Math.max(0,Math.min(width/2-1,y+j))*width
      for (let i=-1;i<=256;i++) {
        const code=pixels[row+((x+i+width)%width)]
        if (code) { land=true; seen.add(code) }
        tile.writeUInt16LE(code,2*((j+1)*258+i+1))
      }
    }
    if (!land) continue
    const compressed = deflateSync(tile,{level:6})
    index.tiles[[width,x/256,y/256].join('/')] = [offset,compressed.length]
    chunks.push(compressed)
    offset+=compressed.length
  }
  if (width===32768) {
    index.micro = {}
    for (let code=1;code<countries.length;code++)
      if (!seen.has(code)) index.micro[code]=features[code-1].geometry
  }
  console.log(width,seen.size,offset,countries.slice(1).filter((_,i)=>!seen.has(i+1)).map(c=>c.id).join(','))
}
fs.writeFileSync('assets/world/earth.bin',Buffer.concat(chunks))
fs.writeFileSync('assets/world/earth.json',JSON.stringify(index))
