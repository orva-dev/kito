import AppKit
let base = "Resources/"
let root = base+"AppIcon.iconset/"
try FileManager.default.createDirectory(atPath:root,withIntermediateDirectories:true)
func draw(_ size:Int, _ file:String, _ variant:Int=0, hero:Bool=false) throws {
    let w = hero ? 1280 : size, h = hero ? 640 : size
    let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w,pixelsHigh:h,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:rep)
    let c = NSGraphicsContext.current!.cgContext
    let black = NSColor(srgbRed:0.065,green:0.068,blue:0.08,alpha:1)
    let blue = NSColor(srgbRed:0.16,green:0.55,blue:0.91,alpha:1)
    if hero {
        black.setFill()
        c.fill(CGRect(x:0,y:0,width:w,height:h))
        for (s,y,f) in [("Kito",285,116),("Your Mac, hands-free.",226,37),("ORVA   /   DEV",520,19)] {
            (s as NSString).draw(at:NSPoint(x:128,y:y),withAttributes:[.font:NSFont.systemFont(ofSize:CGFloat(f),weight:f>100 ? .semibold:.regular),.foregroundColor:f>100 ? NSColor.white:NSColor.lightGray])
        }
        c.translateBy(x:724,y:94)
    }
    c.scaleBy(x:CGFloat(size)/100,y:CGFloat(size)/100)
    let bg = [blue,NSColor.white,black,NSColor.clear][variant]
    bg.setFill()
    NSBezierPath(roundedRect:NSRect(x:7,y:7,width:86,height:86),xRadius:19,yRadius:19).fill()
    c.translateBy(x:0,y:100)
    c.scaleBy(x:1,y:-1)
    if variant != 3 { c.translateBy(x:13,y:14); c.scaleBy(x:0.74,y:0.74) }
    (variant == 1 ? blue : variant == 3 ? black : NSColor.white).setFill()
    c.move(to:.init(x:50,y:12))
    for d in [1.0,-1.0] {
        func pt(_ x:Double,_ y:Double)->CGPoint {CGPoint(x:50+d*x,y:y)}
        c.move(to:pt(0,12))
        c.addCurve(to:pt(45,37),control1:pt(13,12),control2:pt(22,33))
        c.addCurve(to:pt(23,64),control1:pt(55,39),control2:pt(30,61))
        c.addCurve(to:pt(-0.5,69),control1:pt(14,68),control2:pt(8,69))
        c.closePath(); c.fillPath()
    }
    c.move(to:.init(x:48,y:65))
    c.addQuadCurve(to:.init(x:69,y:90),control:.init(x:48,y:88))
    c.addQuadCurve(to:.init(x:53,y:65),control:.init(x:54,y:83))
    c.fillPath()
    black.setFill()
    if variant == 3 {c.setBlendMode(.clear)}
    for x in [35,57] { NSBezierPath(roundedRect:.init(x:x,y:37,width:8,height:12),xRadius:4,yRadius:4).fill() }
    NSGraphicsContext.current = nil
    try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:file))
}
for n in [16,32,128,256,512] {
    for scale in [1,2] { try draw(n*scale,root+"icon_\(n)x\(n)\(scale==2 ? "@2x":"").png") }
}
try draw(1024,base+"Light.png",1)
try draw(1024,base+"Dark.png",2)
try draw(64,base+"Menu.png",3)
