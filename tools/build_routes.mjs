// Node 22+. Run after build_admin.mjs. Natural Earth v5.1.2, public domain.
import fs from 'node:fs'
import {createHash} from 'node:crypto'
import {deflateSync} from 'node:zlib'
function features(name,digest){
  const raw=fs.readFileSync('.godot/'+name+'.json')
  if(createHash('sha256').update(raw).digest('hex')!==digest) throw Error(name)
  return JSON.parse(raw).features
}
const dir='assets/world/'
const {cells,regions}=JSON.parse(fs.readFileSync(dir+'admin.json'))
const bytes=fs.readFileSync(dir+'admin.bin')
const ids=['',...Object.keys(regions)]
const codes=new Map(ids.map((v,i)=>[v,i]))
const width=7200,height=3600
const land=new Uint16Array(width*height)
const seen=new Set()
for(const spans of Object.values(cells)) for(const [id,start,length] of spans){
  if(seen.has(start)) continue
  seen.add(start)
  const rows=new Map()
  for(let k=start;k<start+length;){
    const count=bytes.readUInt32LE(k); k+=4
    let x0,y0
    for(let i=0;i<count;i++,k+=8){
      const x=(bytes.readFloatLE(k)+180)*20-.5,y=(bytes.readFloatLE(k+4)+90)*20-.5
      if(i) for(let j=Math.ceil(Math.min(y,y0));j<Math.max(y,y0);j++){
        if(!rows.has(j)) rows.set(j,[])
        rows.get(j).push(Math.ceil(x0+(x-x0)*(j-y0)/(y-y0)))
      }
      x0=x;y0=y
    }
  }
  for(const [y,xs] of rows){
    xs.sort((a,b)=>a-b)
    if(xs.length%2) throw Error('open polygon')
    for(let i=0;i<xs.length;i+=2) land.fill(codes.get(id),y*width+xs[i],y*width+xs[i+1])
  }
}
function mark(x,y,flag){
  const i=Math.floor((y+90)*20)*width+Math.floor((x+180)*20)
  if(land[i]) land[i]|=flag
}
function lines(list,flag){
  for(const {geometry:g,properties:p} of list){
    if(/ferry/i.test(p.type)) continue
    for(const ring of g.type==='LineString'?[g.coordinates]:g.coordinates){
      for(let i=1;i<ring.length;i++){
        const [x,y]=ring[i-1],dx=ring[i][0]-x,dy=ring[i][1]-y
        if(Math.abs(dx)>180) continue
        const steps=Math.max(1,Math.ceil(Math.hypot(dx,dy)*60))
        for(let j=0;j<=steps;j++) mark(x+dx*j/steps,y+dy*j/steps,flag)
      }
    }
  }
}
lines(features('roads','66a0c7b438e92fd124822cc5921cfa11042f48c294ade5e0f03f2c6640fd0248'),8192)
lines(features('rivers_lake_centerlines','bb854a900ecbd3b408df46d5e16e3e0f974ba55993f9d8b5c26e855273c0905a'),16384)
for(const f of features('geography_regions_elevation_points','f98a16867867146ec4146d6d4b18c823eeedb2825947de666116cf9a4e3f43cb')){
  if(f.properties.elevation>=3000) mark(...f.geometry.coordinates,32768)
}
const tiles={},parts=[]
let offset=0
for(let y=0;y<height;y+=120) for(let x=0;x<width;x+=120){
  const buffer=Buffer.alloc(28800)
  let any=false
  for(let j=0;j<120;j++) for(let i=0;i<120;i++){
    const value=land[(y+j)*width+x+i]
    buffer.writeUInt16LE(value,2*(j*120+i))
    if(value) any=true
  }
  if(!any) continue
  const compressed=deflateSync(buffer)
  tiles[(y/120)*60+x/120]=[offset,compressed.length]
  parts.push(compressed);offset+=compressed.length
}
fs.writeFileSync(dir+'routes.bin',Buffer.concat(parts))
fs.writeFileSync(dir+'routes.json',JSON.stringify({ids,owners:ids.map(id=>id?regions[id][1]:''),tiles}))
console.log(Object.keys(tiles).length,offset)
