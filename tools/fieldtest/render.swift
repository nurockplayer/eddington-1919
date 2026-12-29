import Cocoa
import CoreText
var fonts=[String:CGFont](), textures=[String:CGImage](), inks=[String:CGColor]()
func path(_ name:String) -> URL { URL(fileURLWithPath:name.replacingOccurrences(of:"res://",with:"")) }
func color(_ s:String) -> CGColor {
  if let c = inks[s] {return c}
  let value=UInt32(s,radix:16)!
  let c = CGColor(srgbRed:CGFloat(value>>24)/255,green:CGFloat((value>>16)&255)/255,blue:CGFloat((value>>8)&255)/255,alpha:CGFloat(value&255)/255)
  inks[s]=c
  return c
}
func render(_ file:URL) throws {
 let target=CGContext(data:nil,width:1120,height:630,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
 target.scaleBy(x:0.7,y:0.7)
 let items = try JSONSerialization.jsonObject(with:Data(contentsOf:file)) as! [[Any]]
 for item in items {
  let op=item[0] as! String, ink=color(item[1] as! String)
  func val(_ k:Int)->CGFloat{ CGFloat((item[k] as! NSNumber).doubleValue) }
  func pt(_ k:Int)->CGPoint{CGPoint(x:val(k),y:900-val(k+1))}
  target.setFillColor(ink)
  target.setStrokeColor(ink)
  switch op {
  case "text":
    let name=item[6] as! String
    if fonts[name] == nil {fonts[name]=CGFont(CGDataProvider(url:path(name) as CFURL)!)}
    let face=CTFontCreateWithGraphicsFont(fonts[name]!,val(5),nil,nil)
    let span=NSAttributedString(string:item[4] as! String,attributes:[NSAttributedString.Key(kCTFontAttributeName as String):face,NSAttributedString.Key(kCTForegroundColorAttributeName as String):ink])
    target.textPosition=pt(2); CTLineDraw(CTLineCreateWithAttributedString(span),target)
  case "image","rect","circle":
    let rect=CGRect(x:val(2),y:900-val(3)-val(5),width:val(4),height:val(5))
    if op == "image" {
      let name=item[6] as! String
      if textures[name] == nil {textures[name]=CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithURL(path(name) as CFURL,nil)!,0,nil)}
      let full=textures[name]!
      let tile=full.cropping(to:CGRect(x:val(7),y:val(8),width:val(9),height:val(10))) ?? full
      target.saveGState(); target.setAlpha(ink.alpha); target.draw(tile,in:rect); target.restoreGState()
      target.saveGState(); target.setBlendMode(.multiply);target.fill(rect);target.restoreGState()
    } else {
      if op == "rect" {target.addRect(rect)} else {target.addEllipse(in:rect)}
      target.setLineWidth(abs(val(6)))
      target.drawPath(using: val(6) < 0 ? .fill : .stroke)
    }
  case "arc":
    target.setLineWidth(val(7))
    target.addArc(center:pt(2),radius:val(4),startAngle:-val(5),endAngle:-val(6),clockwise:true); target.strokePath()
  case "line","dash":
    target.setLineWidth(val(6))
    if op == "dash" {target.setLineDash(phase:0,lengths:[val(7),val(7)])}
    target.move(to:pt(2));target.addLine(to:pt(4));target.strokePath()
    if op == "dash" {target.setLineDash(phase:0,lengths:[])}
  case "path":
    target.setLineWidth(abs(val(2)));target.move(to:pt(3))
    for i in stride(from:5,to:item.count,by:2) {target.addLine(to:pt(i))}
    target.drawPath(using: val(2)<0 ? .fill : .stroke)
  default: break
  }
 }
 let output = file.deletingPathExtension().appendingPathExtension("png")
 let dest=CGImageDestinationCreateWithURL(output as CFURL,"public.png" as CFString,1,nil)!
 CGImageDestinationAddImage(dest,target.makeImage()!,nil)
 precondition(CGImageDestinationFinalize(dest), "Cannot save the playtest frame")
}
for folder in CommandLine.arguments.dropFirst() {
  try autoreleasepool { try render(URL(fileURLWithPath: folder).appendingPathComponent("frame.json")) }
}
