// Node 22+, pinned Natural Earth 5.1.2. Run at project root.
import fs from 'node:fs'
import {createHash} from 'node:crypto'
const raw = fs.readFileSync(process.argv[2])
if (createHash('sha256').update(raw).digest('hex') !==
    'ff5e330cf097a639cc413ab849814d605ba76307235e3a9eba5d1aa0491beba1')
  throw Error('Unexpected Admin-1 source')
const existing = JSON.parse(fs.readFileSync('data/regional_territories.json')).regions
const aliases = new Map(existing.map(r=>[r.source_feature_id,r.id]))
const regions={}, cells={}, chunks=[]
let offset=0
for (const {properties:p,geometry:g} of JSON.parse(raw).features) {
  const id=aliases.get(p.iso_3166_2) || p.adm1_code
  if (regions[id]) throw Error('Duplicate '+id)
  regions[id]=[p.name_en || p.name || id,p.adm0_a3.toLowerCase(),p.adm1_code]
  for (const rings of g.type==='Polygon' ? [g.coordinates] : g.coordinates) {
    let west=180,east=-180,south=90,north=-90
    const start=offset
    for (const ring of rings) {
      const bytes=Buffer.alloc(4+ring.length*8)
      bytes.writeUInt32LE(ring.length)
      ring.forEach(([x,y],i)=>{
        west=Math.min(west,x); east=Math.max(east,x)
        south=Math.min(south,y); north=Math.max(north,y)
        bytes.writeFloatLE(x,4+i*8); bytes.writeFloatLE(y,8+i*8)
      })
      chunks.push(bytes)
      offset+=bytes.length
    }
    for(let x=Math.floor(west/2);x<=Math.floor(east/2);x++)
      for(let y=Math.floor(south/2);y<=Math.floor(north/2);y++)
        (cells[x+','+y]??=[]).push([id,start,offset-start])
  }
}
for(const id of aliases.values()) if(!regions[id]) throw Error('Missing '+id)
fs.writeFileSync('assets/world/admin.bin',Buffer.concat(chunks))
fs.writeFileSync('assets/world/admin.json',JSON.stringify({regions,cells}))
console.log(Object.keys(regions).length,Object.keys(cells).length,offset)
