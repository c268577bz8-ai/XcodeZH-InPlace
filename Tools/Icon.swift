import AppKit
let dir=URL(fileURLWithPath:CommandLine.arguments[1])
try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)

func draw(_ n:Int)->NSBitmapImageRep {
    let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    let ctx=NSGraphicsContext(bitmapImageRep:rep)!
    NSGraphicsContext.current=ctx
    let cg=ctx.cgContext
    cg.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
    cg.interpolationQuality = .high
    let inset:CGFloat=96
    let rect=NSRect(x:inset,y:inset,width:1024-2*inset,height:1024-2*inset)
    let shape=NSBezierPath(roundedRect:rect,xRadius:190,yRadius:190)
    cg.saveGState()
    cg.setShadow(offset:CGSize(width:0,height:-14),blur:34,color:NSColor(srgbRed:0.05,green:0.18,blue:0.5,alpha:0.45).cgColor)
    NSColor(srgbRed:0.10,green:0.36,blue:0.86,alpha:1).setFill()
    shape.fill()
    cg.restoreGState()
    shape.addClip()
    let colors=[
        NSColor(srgbRed:0.38,green:0.68,blue:1.00,alpha:1).cgColor,
        NSColor(srgbRed:0.16,green:0.45,blue:0.96,alpha:1).cgColor,
        NSColor(srgbRed:0.06,green:0.24,blue:0.72,alpha:1).cgColor
    ] as CFArray
    let grad=CGGradient(colorsSpace:CGColorSpace(name:CGColorSpace.sRGB)!,colors:colors,locations:[0,0.55,1])!
    cg.drawLinearGradient(grad,start:CGPoint(x:inset,y:1024-inset),end:CGPoint(x:1024-inset,y:inset),options:[])
    let gloss=NSBezierPath(roundedRect:NSRect(x:inset,y:1024-inset-300,width:1024-2*inset,height:300),xRadius:190,yRadius:190)
    NSColor.white.withAlphaComponent(0.10).setFill()
    gloss.fill()
    let cfg=NSImage.SymbolConfiguration(pointSize:620,weight:.medium)
    let hammer=NSImage(systemSymbolName:"hammer.fill",accessibilityDescription:nil)!.withSymbolConfiguration(cfg)!
    let tinted=NSImage(size:hammer.size)
    tinted.lockFocus()
    NSColor.white.set()
    let r=NSRect(origin:.zero,size:hammer.size)
    hammer.draw(in:r)
    r.fill(using:.sourceAtop)
    tinted.unlockFocus()
    let h:CGFloat=560
    let w=h*tinted.size.width/tinted.size.height
    tinted.draw(in:NSRect(x:500-w/2,y:540-h/2,width:w,height:h))
    if n>=64 {
        let badge=NSBezierPath(ovalIn:NSRect(x:640,y:200,width:240,height:240))
        NSColor.white.setFill(); badge.fill()
        let s="A" as NSString
        let a:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:168,weight:.bold),.foregroundColor:NSColor(srgbRed:0.10,green:0.36,blue:0.86,alpha:1)]
        let sz=s.size(withAttributes:a)
        s.draw(at:NSPoint(x:760-sz.width/2,y:320-sz.height/2),withAttributes:a)
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

for pt in [16,32,128,256,512] {
    for scale in [1,2] {
        let n=pt*scale
        let rep=draw(n)
        let name="icon_\(pt)x\(pt)" + (scale==2 ? "@2x" : "") + ".png"
        try rep.representation(using:.png,properties:[:])!.write(to:dir.appendingPathComponent(name))
    }
}
