#!/usr/bin/env swift
// Draws the app icon: a tilted stack of two "widgets" with a check mark, on the brand gradient.
// Usage: swift Scripts/make-app-icon.swift WidgetFactory/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png

import AppKit
import CoreGraphics

let size = 1024
let output = CommandLine.arguments.dropFirst().first ?? "AppIcon.png"

let space = CGColorSpace(name: CGColorSpace.sRGB)!
let context = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space,
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

func color(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

// Background: indigo to deep green, the two colours the app is built around.
let gradient = CGGradient(
    colorsSpace: space, colors: [color(0x330099), color(0x441587), color(0x026C47)] as CFArray,
    locations: [0, 0.45, 1])!
context.drawLinearGradient(
    gradient, start: CGPoint(x: 0, y: size), end: CGPoint(x: size, y: 0), options: [])

func roundedRect(_ rect: CGRect, radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

// Back card.
context.saveGState()
context.translateBy(x: 512, y: 512)
context.rotate(by: .pi / 18)
context.setFillColor(color(0xFFFFFF, alpha: 0.28))
context.addPath(roundedRect(CGRect(x: -250, y: -300, width: 560, height: 560), radius: 120))
context.fillPath()
context.restoreGState()

// Front card.
let card = CGRect(x: 212, y: 232, width: 560, height: 560)
context.setShadow(offset: CGSize(width: 0, height: -18), blur: 50, color: color(0x000000, alpha: 0.30))
context.setFillColor(color(0xFFFFFF))
context.addPath(roundedRect(card, radius: 120))
context.fillPath()
context.setShadow(offset: .zero, blur: 0, color: nil)

// Check mark.
context.setStrokeColor(color(0x026C47))
context.setLineWidth(74)
context.setLineCap(.round)
context.setLineJoin(.round)
context.move(to: CGPoint(x: 360, y: 510))
context.addLine(to: CGPoint(x: 462, y: 408))
context.addLine(to: CGPoint(x: 636, y: 620))
context.strokePath()

let image = context.makeImage()!
let bitmap = NSBitmapImageRep(cgImage: image)
let png = bitmap.representation(using: .png, properties: [:])!
try png.write(to: URL(fileURLWithPath: output))
print("Wrote \(output)")
