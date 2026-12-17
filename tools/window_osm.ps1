# Stream sorted Geofabrik DenseNodes and ways, retaining only a window plus a margin.
param([string]$Pbf,[double]$Lon,[double]$Lat,[string]$OutputFile)
$ErrorActionPreference='Stop'
Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.IO;
using System.Text;
using System.IO.Compression;
using System.Text.Json;
public static class OsmWindow {
 static long Read(ref ReadOnlySpan<byte> s){
    long v=0;
    for(int shift=0;shift<64;shift+=7){
        byte b=s[0]; s=s.Slice(1);
        v|=(long)(b&127)<<shift;
        if(b<128)return v;
    }
    throw new InvalidDataException();
 }
 static long Delta(ref ReadOnlySpan<byte> s){ long v=Read(ref s); return (v>>1)^-(v&1); }
 static int Next(ref ReadOnlySpan<byte> s,out ReadOnlySpan<byte> bytes,out long value){
    int tag=(int)Read(ref s); value=Read(ref s); bytes=default;
    if((tag&7)==2){ bytes=s.Slice(0,(int)value); s=s.Slice((int)value); }
    else if((tag&7)!=0)throw new InvalidDataException();
    return tag>>3;
 }
 static ReadOnlySpan<byte> Field(ReadOnlySpan<byte> s,int key){
    var original=s;
    while(!s.IsEmpty){if(Next(ref s,out var b,out _)==key)return original.Slice(original.Length-s.Length-b.Length,b.Length);}
    return default;
 }
 public static void Extract(string path,double lon,double lat,string output){
    using var f=File.OpenRead(path);
    using var writer=new StreamWriter(output);
    var nodes=new Dictionary<long,double[]>();
    var head=new byte[4]; int ways=0;
    while(f.Position<f.Length){
        f.ReadExactly(head);
        var header=new byte[System.Buffers.Binary.BinaryPrimitives.ReadInt32BigEndian(head)];
        f.ReadExactly(header);
        ReadOnlySpan<byte> h=header;
        int size=0;
        while(!h.IsEmpty)if(Next(ref h,out _,out long n)==3)size=(int)n;
        if(size<=0||size>33554432)throw new InvalidDataException();
        var blob=new byte[size]; f.ReadExactly(blob);
        if(Encoding.UTF8.GetString(Field(header,1))!="OSMData")continue;
        using var stream=new MemoryStream(Field(blob,3).ToArray());
        using var z=new ZLibStream(stream,CompressionMode.Decompress);
        using var buffer=new MemoryStream(); z.CopyTo(buffer);
        ReadOnlySpan<byte> block=buffer.GetBuffer().AsSpan(0,(int)buffer.Length);
        var strings=Field(block,1);
        List<string> table=null;
        while(!block.IsEmpty){
            int k=Next(ref block,out var group,out var setting);
            if((k==17&&setting!=100)||((k==19||k==20)&&setting!=0))throw new InvalidDataException("Unsupported PBF scale");
            if(k!=2)continue;
            while(!group.IsEmpty){
                int type=Next(ref group,out var entity,out _);
                if(type==2){
                    var ids=Field(entity,1);var ys=Field(entity,8);var xs=Field(entity,9);
                    long x=0,y=0,id=0;
                    while(!ids.IsEmpty){
                        id+=Delta(ref ids);x+=Delta(ref xs);y+=Delta(ref ys);
                        if(Math.Abs(y*1e-7-lat)<.042 && Math.Abs(x*1e-7-lon)<.065)
                            nodes[id]=new double[]{x*1e-7,y*1e-7};
                    }
                }else if(type==3){
                    var refs=Field(entity,8);long id=0;List<double[]> points=null;
                    while(!refs.IsEmpty){
                        id+=Delta(ref refs);
                        if(nodes.TryGetValue(id,out var p)){
                            if(points==null)points=new List<double[]>();
                            points.Add(p);
                        }else if(points!=null)break;
                    }
                    if(points==null||points.Count<2)continue;
                    if(table==null){
                        table=new List<string>();
                        while(!strings.IsEmpty){ Next(ref strings,out var b,out _);table.Add(Encoding.UTF8.GetString(b)); }
                    }
                    var keys=Field(entity,2);var vals=Field(entity,3);
                    var tags=new Dictionary<string,string>();
                    while(!keys.IsEmpty)tags[table[(int)Read(ref keys)]]=table[(int)Read(ref vals)];
                    writer.WriteLine(JsonSerializer.Serialize(new {tags,points})); ways++;
                }
            }
        }
    }
    Console.WriteLine("Local nodes "+nodes.Count+" ways "+ways);
 }
}
"@
[OsmWindow]::Extract((Resolve-Path $Pbf).Path,$Lon,$Lat,[IO.Path]::GetFullPath($OutputFile,(Get-Location).Path))
