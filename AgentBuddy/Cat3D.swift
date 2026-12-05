import SwiftUI
import SceneKit
import simd

// MARK: - Small helpers

private func v(_ x: Float, _ y: Float, _ z: Float) -> SIMD3<Float> { SIMD3(x, y, z) }

private func pbr(_ color: NSColor, rough: CGFloat = 0.6, metal: CGFloat = 0, emission: NSColor? = nil) -> SCNMaterial {
    let m = SCNMaterial()
    m.lightingModel = .physicallyBased
    m.diffuse.contents = color
    m.roughness.contents = rough
    m.metalness.contents = metal
    if let emission { m.emission.contents = emission }
    return m
}

private func nsColor(_ c: Color) -> NSColor { NSColor(c).usingColorSpace(.sRGB) ?? .white }

private extension SCNNode {
    convenience init(_ g: SCNGeometry, _ m: SCNMaterial, _ p: SIMD3<Float> = .zero, scale: SIMD3<Float> = .one) {
        g.materials = [m]
        self.init(geometry: g)
        simdPosition = p
        simdScale = scale
    }
}

/// A stroked 2D path (in the XY plane) extruded into a thin 3D shape.
private func strokeShape(_ build: (CGMutablePath) -> Void, width: CGFloat, depth: CGFloat = 0.03) -> SCNShape {
    let p = CGMutablePath()
    build(p)
    let stroked = p.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 2)
    let bez = NSBezierPath(cgPath: stroked)
    bez.flatness = 0.002
    let s = SCNShape(path: bez, extrusionDepth: depth)
    s.chamferRadius = 0
    return s
}

private func fillShape(_ build: (CGMutablePath) -> Void, depth: CGFloat, chamfer: CGFloat = 0) -> SCNShape {
    let p = CGMutablePath()
    build(p)
    let bez = NSBezierPath(cgPath: p)
    bez.flatness = 0.002
    let s = SCNShape(path: bez, extrusionDepth: depth)
    s.chamferRadius = chamfer
    return s
}

private func text3D(_ string: String, size: CGFloat, color: NSColor, emission: NSColor? = nil) -> SCNNode {
    let t = SCNText(string: string, extrusionDepth: 2)
    t.font = NSFont.systemFont(ofSize: 10, weight: .heavy)
    t.flatness = 0.2
    t.chamferRadius = 0.6
    let n = SCNNode(t, pbr(color, rough: 0.35, emission: emission))
    let (minB, maxB) = n.boundingBox
    n.pivot = SCNMatrix4MakeTranslation((minB.x + maxB.x) / 2, (minB.y + maxB.y) / 2, (minB.z + maxB.z) / 2)
    let s = Float(size / 10)
    n.simdScale = v(s, s, s)
    let holder = SCNNode()
    holder.addChildNode(n)
    return holder
}

private func smoothstep(_ x: Double) -> Double { let c = min(1, max(0, x)); return c * c * (3 - 2 * c) }
private func fract(_ x: Double) -> Double { x - floor(x) }

// MARK: - Pose

private enum Eyes3D { case open, wide, focused, happy, sleep, content, shocked }
private enum Mouth3D { case cat, open, talk, smile, worried }
private enum Prop3D { case none, mug, magnifier, phone, hammer, plane }

private struct Target {
    var headYaw: Float = 0.2      // + turns towards the laptop
    var headPitch: Float = 0.08   // + looks down
    var headRoll: Float = 0
    var headDrop: Float = 0
    var lean: Float = 0
    var leftPaw = v(-0.46, 0.06, 0.42)
    var rightPaw = v(0.02, 0.06, 0.42)
    var ear: Float = 0            // + flattened
    var tailSpeed = 1.6, tailAmp = 0.12
    var eyes: Eyes3D = .open
    var mouth: Mouth3D = .cat
    var look = SIMD2<Float>(0.02, -0.01)
    var glasses = false, hat = false
    var prop: Prop3D = .none
    var blush: Float = 0.35
    var jump: Float = 0
    var shake: Float = 0
    var blinks = true
}

// MARK: - Controller

/// Builds and animates the 3D cat scene. `update(t:)` is called every frame.
final class Cat3DController: NSObject, SCNSceneRendererDelegate {
    let scene = SCNScene()
    let cameraNode = SCNNode()

    var activity: Activity = .sleeping {
        didSet { if activity != oldValue { activityChanged = true } }
    }
    var fur: CatColor = .orange { didSet { if fur != oldValue { applyFur() } } }
    /// Mouse reactions: when the cat was last clicked, and where the mouse is over it.
    var pokedAt: Date?
    var hoverX: CGFloat?
    private var pokeAge: Double? {
        guard let p = pokedAt else { return nil }
        let age = Date().timeIntervalSince(p)
        return age < 1.8 ? age : nil
    }
    var timeOffset: Double = 0

    private var activityChanged = true
    private let catX: Float = -0.24

    // cat parts
    private let catRoot = SCNNode()
    private let body = SCNNode()
    private let headPivot = SCNNode()
    private let head = SCNNode()
    private var earPivots: [SCNNode] = []
    private var openEyes: [SCNNode] = []
    private var eyeHighlights: [SCNNode] = []
    private let openEyeGroup = SCNNode(), happyEyes = SCNNode(), closedEyes = SCNNode(), shockedEyes = SCNNode()
    private let catMouth = SCNNode(), openMouth = SCNNode(), smileMouth = SCNNode(), worriedMouth = SCNNode()
    private var blush: [SCNNode] = []
    private let glasses = SCNNode(), hat = SCNNode()
    private let armL = SCNNode(), armR = SCNNode(), pawL = SCNNode(), pawR = SCNNode()
    private var tail: [SCNNode] = []

    // world
    private let screenMaterial = pbr(.black, rough: 0.25)
    private let mug = SCNNode(), magnifier = SCNNode(), phone = SCNNode(), hammer = SCNNode(), plane = SCNNode()

    // effects
    private var zzz: [SCNNode] = []
    private let question = text3D("?", size: 0.42, color: .white)
    private let exclaim = text3D("!", size: 0.5, color: NSColor.systemYellow)
    private let thought = SCNNode()
    private var thoughtDots: [SCNNode] = []
    private var confetti: [SCNNode] = []
    private var hearts: [SCNNode] = []
    private var codeBits: [SCNNode] = []
    private let sweat = SCNNode()

    // materials that follow the coat colour
    private let furMat = pbr(.orange, rough: 0.62)
    private let stripeMat = pbr(.brown, rough: 0.62)
    private let bellyMat = pbr(.white, rough: 0.7)
    private let eyeMat = pbr(.black, rough: 0.08)
    private let lineMat = pbr(.black, rough: 0.5)
    private let pinkMat = pbr(NSColor(red: 1, green: 0.62, blue: 0.68, alpha: 1), rough: 0.5)

    // smoothed pose state
    private var cur = Target()
    private var lastT: Double?
    private var eyeKind: Eyes3D = .open
    private var eyeSwitchAt = -10.0
    private var screenUpdatedAt = 0.0

    override init() {
        super.init()
        build()
        applyFur()
    }

    // MARK: build

    private func build() {
        scene.background.contents = NSColor.clear
        scene.lightingEnvironment.contents = Self.environmentImage()
        scene.lightingEnvironment.intensity = 0.55

        let cam = SCNCamera()
        cam.fieldOfView = 22
        cam.zNear = 0.1
        cam.zFar = 50
        cam.wantsHDR = false
        cameraNode.camera = cam
        cameraNode.simdPosition = v(0.1, 1.7, 6.2)
        cameraNode.look(at: SCNVector3(0.1, 0.78, 0))
        scene.rootNode.addChildNode(cameraNode)

        buildLights()
        buildDesk()
        buildLaptop()
        buildCat()
        buildProps()
        buildEffects()
    }

    private func buildLights() {
        let key = SCNLight()
        key.type = .directional
        key.intensity = 900
        key.color = NSColor(red: 1, green: 0.97, blue: 0.92, alpha: 1)
        key.castsShadow = true
        key.shadowMode = .deferred
        key.shadowSampleCount = 8
        key.shadowRadius = 5
        key.shadowColor = NSColor(white: 0, alpha: 0.38)
        key.orthographicScale = 3
        key.automaticallyAdjustsShadowProjection = true
        let keyNode = SCNNode()
        keyNode.light = key
        keyNode.eulerAngles = SCNVector3(-0.95, -0.55, 0)
        scene.rootNode.addChildNode(keyNode)

        let rim = SCNLight()
        rim.type = .directional
        rim.intensity = 650
        rim.color = NSColor(red: 0.75, green: 0.85, blue: 1, alpha: 1)
        let rimNode = SCNNode()
        rimNode.light = rim
        rimNode.eulerAngles = SCNVector3(-0.5, 2.6, 0) // from behind
        scene.rootNode.addChildNode(rimNode)

        let fill = SCNLight()
        fill.type = .ambient
        fill.intensity = 160
        fill.color = NSColor(red: 0.95, green: 0.9, blue: 1, alpha: 1)
        let fillNode = SCNNode()
        fillNode.light = fill
        scene.rootNode.addChildNode(fillNode)

    }

    private func buildDesk() {
        let top = SCNBox(width: 3.3, height: 0.22, length: 1.45, chamferRadius: 0.07)
        let wood = pbr(NSColor(red: 0.6, green: 0.4, blue: 0.25, alpha: 1), rough: 0.85)
        wood.diffuse.contents = Self.woodImage()
        let desk = SCNNode(top, wood, v(0.12, -0.11, 0))
        scene.rootNode.addChildNode(desk)

        // plant
        let pot = SCNNode(SCNCylinder(radius: 0.11, height: 0.2), pbr(NSColor(red: 0.85, green: 0.45, blue: 0.35, alpha: 1), rough: 0.7), v(1.5, 0.1, -0.35))
        scene.rootNode.addChildNode(pot)
        let leafMat = pbr(NSColor(red: 0.3, green: 0.68, blue: 0.4, alpha: 1), rough: 0.6)
        for (i, a) in [-0.45, 0.0, 0.45].enumerated() {
            let leaf = SCNNode(SCNSphere(radius: 0.09), leafMat, v(1.5 + Float(sin(a)) * 0.08, 0.32 + Float(i % 2) * 0.03, -0.35), scale: v(0.55, 1.6, 0.35))
            leaf.eulerAngles.z = CGFloat(-a)
            leaf.name = "leaf\(i)"
            scene.rootNode.addChildNode(leaf)
        }
    }

    private func buildLaptop() {
        let laptop = SCNNode()
        laptop.simdPosition = v(0.76, 0, 0.12)
        laptop.eulerAngles.y = -0.5
        scene.rootNode.addChildNode(laptop)

        let alu = pbr(NSColor(white: 0.82, alpha: 1), rough: 0.32, metal: 0.85)
        laptop.addChildNode(SCNNode(SCNBox(width: 0.98, height: 0.045, length: 0.66, chamferRadius: 0.02), alu, v(0, 0.022, 0)))
        // keyboard well + trackpad
        laptop.addChildNode(SCNNode(SCNBox(width: 0.84, height: 0.006, length: 0.3, chamferRadius: 0.004),
                                    pbr(NSColor(white: 0.18, alpha: 1), rough: 0.6), v(0, 0.046, -0.1)))
        laptop.addChildNode(SCNNode(SCNBox(width: 0.32, height: 0.004, length: 0.17, chamferRadius: 0.01),
                                    pbr(NSColor(white: 0.72, alpha: 1), rough: 0.3, metal: 0.8), v(0, 0.046, 0.18)))

        let hinge = SCNNode()
        hinge.simdPosition = v(0, 0.045, -0.33)
        hinge.eulerAngles.x = -0.22 // lid leans back a little
        laptop.addChildNode(hinge)
        hinge.addChildNode(SCNNode(SCNBox(width: 0.98, height: 0.64, length: 0.03, chamferRadius: 0.02), alu, v(0, 0.32, 0)))
        hinge.addChildNode(SCNNode(SCNBox(width: 0.92, height: 0.58, length: 0.004, chamferRadius: 0.01),
                                   pbr(NSColor(white: 0.05, alpha: 1), rough: 0.2), v(0, 0.32, 0.016)))
        screenMaterial.lightingModel = .constant
        screenMaterial.diffuse.contents = NSColor.black
        hinge.addChildNode(SCNNode(SCNPlane(width: 0.84, height: 0.52), screenMaterial, v(0, 0.33, 0.019)))
    }

    private func buildCat() {
        scene.rootNode.addChildNode(catRoot)

        // body + belly
        body.geometry = SCNSphere(radius: 0.5)
        body.geometry?.materials = [furMat]
        body.simdPosition = v(catX, 0.46, -0.12)
        body.simdScale = v(1.06, 0.98, 0.9)
        catRoot.addChildNode(body)
        catRoot.addChildNode(SCNNode(SCNSphere(radius: 0.28), bellyMat, v(catX, 0.44, 0.2), scale: v(1, 1.2, 0.42)))

        buildTail()

        // head on a neck pivot so it can turn / nod / tilt
        headPivot.simdPosition = v(catX, 0.8, -0.06)
        catRoot.addChildNode(headPivot)
        head.simdPosition = v(0, 0.4, 0.06)
        headPivot.addChildNode(head)
        head.addChildNode(SCNNode(SCNSphere(radius: 0.46), furMat, .zero, scale: v(1.2, 0.97, 0.98)))
        // cheek fluff
        for s: Float in [-1, 1] {
            head.addChildNode(SCNNode(SCNSphere(radius: 0.17), furMat, v(0.44 * s, -0.1, 0.05), scale: v(1.0, 0.8, 0.9)))
        }

        // ears
        for s: Float in [-1, 1] {
            let pivot = SCNNode()
            pivot.simdPosition = v(0.3 * s, 0.3, -0.02)
            head.addChildNode(pivot)
            let outer = SCNNode(SCNCone(topRadius: 0.015, bottomRadius: 0.17, height: 0.33), furMat, v(0, 0.13, 0))
            pivot.addChildNode(outer)
            let inner = SCNNode(SCNCone(topRadius: 0.01, bottomRadius: 0.11, height: 0.24), pinkMat, v(0, 0.1, 0.07), scale: v(1, 1, 0.45))
            pivot.addChildNode(inner)
            earPivots.append(pivot)
        }

        // tabby stripes on the forehead
        for (i, x) in [-0.1, 0.0, 0.1].enumerated() {
            let s = SCNNode(SCNCapsule(capRadius: 0.024, height: i == 1 ? 0.17 : 0.13), stripeMat,
                            v(Float(x), 0.31, 0.32))
            s.eulerAngles.x = -0.75
            head.addChildNode(s)
        }

        // muzzle, chin, nose
        for s: Float in [-1, 1] {
            head.addChildNode(SCNNode(SCNSphere(radius: 0.105), bellyMat, v(0.075 * s, -0.13, 0.355), scale: v(1, 0.8, 0.75)))
        }
        head.addChildNode(SCNNode(SCNSphere(radius: 0.07), bellyMat, v(0, -0.21, 0.33), scale: v(1.2, 0.7, 0.8)))
        head.addChildNode(SCNNode(SCNSphere(radius: 0.042), pinkMat, v(0, -0.075, 0.44), scale: v(1.35, 0.8, 0.8)))

        // whiskers
        let whiskerMat = pbr(NSColor(white: 1, alpha: 0.85), rough: 0.4)
        for s: Float in [-1, 1] {
            for (i, a) in [-0.12, 0.0, 0.12].enumerated() {
                let w = SCNNode(SCNCylinder(radius: 0.005, height: 0.32), whiskerMat, v(0.27 * s, -0.12 + Float(i - 1) * 0.035, 0.37))
                w.eulerAngles = SCNVector3(0, CGFloat(-0.35 * s), CGFloat(Double(s) * (.pi / 2 + a)))
                head.addChildNode(w)
            }
        }

        // blush
        let blushMat = pbr(NSColor(red: 1, green: 0.45, blue: 0.55, alpha: 1), rough: 0.6)
        blushMat.transparency = 0.5
        for s: Float in [-1, 1] {
            let b = SCNNode(SCNSphere(radius: 0.065), blushMat, v(0.27 * s, -0.08, 0.36), scale: v(1, 0.55, 0.3))
            b.eulerAngles.y = CGFloat(0.55 * s)
            head.addChildNode(b)
            blush.append(b)
        }

        buildEyes()
        buildMouths()
        buildAccessories()

        // arms + paws
        for (arm, paw) in [(armL, pawL), (armR, pawR)] {
            arm.geometry = SCNCapsule(capRadius: 0.085, height: 0.5)
            arm.geometry?.materials = [furMat]
            catRoot.addChildNode(arm)
            paw.geometry = SCNSphere(radius: 0.1)
            paw.geometry?.materials = [bellyMat]
            paw.simdScale = v(1.1, 0.72, 1.2)
            catRoot.addChildNode(paw)
        }
    }

    private func buildTail() {
        for i in 0..<26 {
            let r = 0.082 - Double(i) * 0.0008
            let seg = SCNNode(SCNSphere(radius: r), i >= 20 ? stripeMat : furMat)
            catRoot.addChildNode(seg)
            tail.append(seg)
        }
    }

    private func buildEyes() {
        let eyePositions: [SIMD3<Float>] = [v(-0.17, 0.035, 0.405), v(0.17, 0.035, 0.405)]
        let white = pbr(.white, rough: 0.3, emission: NSColor(white: 0.7, alpha: 1))
        for p in eyePositions {
            let eye = SCNNode(SCNSphere(radius: 0.078), eyeMat, p, scale: v(1, 1.25, 0.55))
            openEyeGroup.addChildNode(eye)
            openEyes.append(eye)
            let hi = SCNNode(SCNSphere(radius: 0.024), white, p + v(0.03, 0.045, 0.045))
            openEyeGroup.addChildNode(hi)
            eyeHighlights.append(hi)
            let hi2 = SCNNode(SCNSphere(radius: 0.012), white, p + v(-0.025, -0.04, 0.045))
            openEyeGroup.addChildNode(hi2)

            // ^ happy arcs
            let happy = SCNNode(strokeShape({ path in
                path.move(to: CGPoint(x: -0.07, y: -0.02))
                path.addQuadCurve(to: CGPoint(x: 0.07, y: -0.02), control: CGPoint(x: 0, y: 0.08))
            }, width: 0.03), lineMat, p + v(0, 0, 0.03))
            happyEyes.addChildNode(happy)
            // ∪ closed / content
            let closed = SCNNode(strokeShape({ path in
                path.move(to: CGPoint(x: -0.07, y: 0.015))
                path.addQuadCurve(to: CGPoint(x: 0.07, y: 0.015), control: CGPoint(x: 0, y: -0.06))
            }, width: 0.028), lineMat, p + v(0, 0, 0.03))
            closedEyes.addChildNode(closed)
            // shocked: big white eye, tiny pupil
            shockedEyes.addChildNode(SCNNode(SCNSphere(radius: 0.085), pbr(.white, rough: 0.2), p, scale: v(1, 1.15, 0.5)))
            shockedEyes.addChildNode(SCNNode(SCNSphere(radius: 0.03), eyeMat, p + v(0, 0, 0.04)))
        }
        for g in [openEyeGroup, happyEyes, closedEyes, shockedEyes] { head.addChildNode(g) }
    }

    private func buildMouths() {
        let at = v(0, -0.165, 0.43)
        catMouth.addChildNode(SCNNode(strokeShape({ p in
            p.move(to: CGPoint(x: 0, y: 0.025))
            p.addQuadCurve(to: CGPoint(x: -0.06, y: 0.0), control: CGPoint(x: -0.02, y: -0.035))
            p.move(to: CGPoint(x: 0, y: 0.025))
            p.addQuadCurve(to: CGPoint(x: 0.06, y: 0.0), control: CGPoint(x: 0.02, y: -0.035))
        }, width: 0.018), lineMat, at + v(0, 0, 0.0)))

        let mouthDark = pbr(NSColor(red: 0.42, green: 0.1, blue: 0.16, alpha: 1), rough: 0.5)
        openMouth.addChildNode(SCNNode(SCNSphere(radius: 0.055), mouthDark, at + v(0, -0.02, -0.01), scale: v(1, 1, 0.45)))
        openMouth.addChildNode(SCNNode(SCNSphere(radius: 0.03), pinkMat, at + v(0, -0.045, 0.01), scale: v(1.2, 0.6, 0.5)))

        smileMouth.addChildNode(SCNNode(fillShape({ p in
            p.move(to: CGPoint(x: -0.08, y: 0.01))
            p.addQuadCurve(to: CGPoint(x: 0.08, y: 0.01), control: CGPoint(x: 0, y: -0.15))
            p.closeSubpath()
        }, depth: 0.02), mouthDark, at + v(0, 0, 0)))
        smileMouth.addChildNode(SCNNode(SCNSphere(radius: 0.03), pinkMat, at + v(0, -0.045, 0.015), scale: v(1.3, 0.6, 0.4)))

        worriedMouth.addChildNode(SCNNode(strokeShape({ p in
            p.move(to: CGPoint(x: -0.08, y: 0))
            for i in 0..<4 {
                p.addQuadCurve(to: CGPoint(x: -0.08 + Double(i + 1) * 0.04, y: 0),
                               control: CGPoint(x: -0.06 + Double(i) * 0.04, y: i.isMultiple(of: 2) ? 0.03 : -0.03))
            }
        }, width: 0.016), lineMat, at + v(0, -0.01, 0)))

        for m in [catMouth, openMouth, smileMouth, worriedMouth] { head.addChildNode(m) }
    }

    private func buildAccessories() {
        // round glasses
        let frame = pbr(NSColor(red: 0.18, green: 0.12, blue: 0.1, alpha: 1), rough: 0.3, metal: 0.3)
        // frames only (no lenses), so the eyes stay fully visible
        for x: Float in [-0.17, 0.17] {
            let ring = SCNNode(SCNTorus(ringRadius: 0.105, pipeRadius: 0.014), frame, v(x, 0.035, 0.47))
            ring.eulerAngles.x = .pi / 2
            glasses.addChildNode(ring)
        }
        let bridge = SCNNode(SCNCylinder(radius: 0.012, height: 0.13), frame, v(0, 0.06, 0.48))
        bridge.eulerAngles.z = .pi / 2
        glasses.addChildNode(bridge)
        head.addChildNode(glasses)

        // yellow hard hat
        let yellow = pbr(NSColor(red: 1, green: 0.78, blue: 0.1, alpha: 1), rough: 0.25)
        hat.addChildNode(SCNNode(SCNSphere(radius: 0.47), yellow, v(0, 0.2, -0.02), scale: v(1.15, 0.72, 1.05)))
        hat.addChildNode(SCNNode(SCNCylinder(radius: 0.55, height: 0.035), yellow, v(0, 0.2, 0.02), scale: v(1.08, 1, 1)))
        let ridge = SCNNode(SCNCapsule(capRadius: 0.04, height: 0.62), pbr(NSColor(red: 1, green: 0.9, blue: 0.45, alpha: 1), rough: 0.3), v(0, 0.52, -0.02))
        ridge.eulerAngles.x = .pi / 2
        hat.addChildNode(ridge)
        head.addChildNode(hat)
    }

    private func buildProps() {
        // coffee mug
        let white = pbr(NSColor(white: 0.97, alpha: 1), rough: 0.25)
        mug.addChildNode(SCNNode(SCNCylinder(radius: 0.085, height: 0.19), white, v(0, 0.095, 0)))
        mug.addChildNode(SCNNode(SCNCylinder(radius: 0.072, height: 0.005), pbr(NSColor(red: 0.35, green: 0.2, blue: 0.1, alpha: 1), rough: 0.2), v(0, 0.17, 0)))
        let handle = SCNNode(SCNTorus(ringRadius: 0.05, pipeRadius: 0.014), white, v(-0.09, 0.1, 0))
        handle.eulerAngles.x = .pi / 2
        mug.addChildNode(handle)
        mug.name = "mug"
        // magnifying glass
        let brass = pbr(NSColor(red: 0.85, green: 0.7, blue: 0.35, alpha: 1), rough: 0.25, metal: 0.9)
        let ring = SCNNode(SCNTorus(ringRadius: 0.12, pipeRadius: 0.018), brass, v(0, 0.22, 0))
        ring.eulerAngles.x = .pi / 2
        magnifier.addChildNode(ring)
        let glassMat = pbr(NSColor(red: 0.7, green: 0.9, blue: 1, alpha: 1), rough: 0.02)
        glassMat.transparency = 0.35
        let g = SCNNode(SCNCylinder(radius: 0.115, height: 0.01), glassMat, v(0, 0.22, 0))
        g.eulerAngles.x = .pi / 2
        magnifier.addChildNode(g)
        magnifier.addChildNode(SCNNode(SCNCylinder(radius: 0.022, height: 0.2), pbr(NSColor(red: 0.35, green: 0.2, blue: 0.12, alpha: 1), rough: 0.5), v(0, 0.02, 0)))
        // phone
        phone.addChildNode(SCNNode(SCNBox(width: 0.17, height: 0.32, length: 0.025, chamferRadius: 0.03), pbr(NSColor(white: 0.12, alpha: 1), rough: 0.3), v(0, 0.16, 0)))
        phone.addChildNode(SCNNode(SCNPlane(width: 0.14, height: 0.27), pbr(.black, emission: NSColor(red: 0.3, green: 0.85, blue: 0.45, alpha: 1)), v(0, 0.16, 0.014)))
        let tick = text3D("✓", size: 0.14, color: .white, emission: .white)
        tick.simdPosition = v(0, 0.16, 0.025)
        phone.addChildNode(tick)
        // hammer
        hammer.addChildNode(SCNNode(SCNCylinder(radius: 0.02, height: 0.34), pbr(NSColor(red: 0.55, green: 0.35, blue: 0.2, alpha: 1), rough: 0.6), v(0, 0.17, 0)))
        hammer.addChildNode(SCNNode(SCNBox(width: 0.2, height: 0.08, length: 0.08, chamferRadius: 0.015), pbr(NSColor(white: 0.6, alpha: 1), rough: 0.3, metal: 0.9), v(0.03, 0.34, 0)))
        // paper plane
        plane.addChildNode(SCNNode(fillShape({ p in
            p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: 0.3, y: 0.06)); p.addLine(to: CGPoint(x: 0, y: 0.12)); p.addLine(to: CGPoint(x: 0.06, y: 0.06)); p.closeSubpath()
        }, depth: 0.02), pbr(.white, rough: 0.5)))

        for p in [mug, magnifier, phone, hammer, plane] {
            p.isHidden = true
            catRoot.addChildNode(p)
        }
    }

    private func buildEffects() {
        for _ in 0..<3 {
            let z = text3D("Z", size: 0.22, color: NSColor(white: 0.95, alpha: 1))
            z.isHidden = true
            scene.rootNode.addChildNode(z)
            zzz.append(z)
        }
        for n in [question, exclaim] { n.isHidden = true; scene.rootNode.addChildNode(n) }

        let cloud = pbr(NSColor(white: 0.98, alpha: 1), rough: 0.5)
        for (r, p) in [(0.045, v(-0.72, 1.5, 0.2)), (0.065, v(-0.86, 1.64, 0.2))] {
            thought.addChildNode(SCNNode(SCNSphere(radius: r), cloud, p))
        }
        for (r, p) in [(0.15, v(-1.05, 1.84, 0.15)), (0.12, v(-1.23, 1.82, 0.15)), (0.12, v(-0.87, 1.82, 0.15)), (0.11, v(-1.05, 1.95, 0.1))] {
            thought.addChildNode(SCNNode(SCNSphere(radius: r), cloud, p))
        }
        for i in 0..<3 {
            let d = SCNNode(SCNSphere(radius: 0.032), pbr(.systemIndigo, rough: 0.3), v(-1.16 + Float(i) * 0.11, 1.84, 0.3))
            thought.addChildNode(d)
            thoughtDots.append(d)
        }
        thought.isHidden = true
        scene.rootNode.addChildNode(thought)

        let colors: [NSColor] = [.systemYellow, .systemPink, .systemTeal, .systemGreen, .systemOrange, .systemPurple]
        for i in 0..<26 {
            let c = SCNNode(SCNBox(width: 0.06, height: 0.09, length: 0.012, chamferRadius: 0.004), pbr(colors[i % colors.count], rough: 0.4))
            c.isHidden = true
            scene.rootNode.addChildNode(c)
            confetti.append(c)
        }
        let heartMat = pbr(NSColor(red: 1, green: 0.35, blue: 0.5, alpha: 1), rough: 0.3)
        for _ in 0..<3 {
            let h = SCNNode(fillShape({ p in
                p.move(to: CGPoint(x: 0, y: -0.09))
                p.addCurve(to: CGPoint(x: -0.1, y: 0.03), control1: CGPoint(x: -0.06, y: -0.05), control2: CGPoint(x: -0.1, y: -0.01))
                p.addArc(center: CGPoint(x: -0.05, y: 0.03), radius: 0.05, startAngle: .pi, endAngle: 0, clockwise: true)
                p.addArc(center: CGPoint(x: 0.05, y: 0.03), radius: 0.05, startAngle: .pi, endAngle: 0, clockwise: true)
                p.addCurve(to: CGPoint(x: 0, y: -0.09), control1: CGPoint(x: 0.1, y: -0.01), control2: CGPoint(x: 0.06, y: -0.05))
            }, depth: 0.04, chamfer: 0.015), heartMat)
            h.isHidden = true
            scene.rootNode.addChildNode(h)
            hearts.append(h)
        }
        for s in ["{ }", "</>", "=>", ";"] {
            let n = text3D(s, size: 0.13, color: NSColor(red: 0.75, green: 0.6, blue: 1, alpha: 1), emission: NSColor(red: 0.5, green: 0.3, blue: 0.9, alpha: 1))
            n.isHidden = true
            scene.rootNode.addChildNode(n)
            codeBits.append(n)
        }
        let water = pbr(NSColor(red: 0.55, green: 0.85, blue: 1, alpha: 1), rough: 0.05)
        sweat.addChildNode(SCNNode(SCNSphere(radius: 0.05), water, .zero))
        sweat.addChildNode(SCNNode(SCNCone(topRadius: 0, bottomRadius: 0.047, height: 0.08), water, v(0, 0.05, 0)))
        sweat.isHidden = true
        head.addChildNode(sweat)
    }

    // MARK: colours & textures

    private func applyFur() {
        // a little deeper than the flat colours: 3D lighting brightens them
        furMat.diffuse.contents = nsColor(fur.fur).blended(withFraction: 0.22, of: nsColor(fur.stripes)) ?? nsColor(fur.fur)
        stripeMat.diffuse.contents = nsColor(fur.stripes)
        bellyMat.diffuse.contents = nsColor(fur.belly).blended(withFraction: 0.08, of: .brown) ?? nsColor(fur.belly)
        eyeMat.diffuse.contents = fur == .black ? NSColor(red: 0.95, green: 0.82, blue: 0.25, alpha: 1) : NSColor(white: 0.06, alpha: 1)
        lineMat.diffuse.contents = fur == .black ? NSColor(white: 0.85, alpha: 1) : NSColor(red: 0.22, green: 0.14, blue: 0.12, alpha: 1)
        furMat.roughness.contents = fur == .black ? 0.5 : 0.62
    }

    private static func environmentImage() -> NSImage {
        let size = NSSize(width: 256, height: 128)
        return NSImage(size: size, flipped: false) { r in
            NSGradient(colors: [NSColor(red: 0.35, green: 0.3, blue: 0.28, alpha: 1),
                                NSColor(red: 0.95, green: 0.92, blue: 0.88, alpha: 1),
                                NSColor(red: 0.75, green: 0.85, blue: 1, alpha: 1)])?.draw(in: r, angle: 90)
            return true
        }
    }

    private static func woodImage() -> NSImage {
        let size = NSSize(width: 512, height: 256)
        return NSImage(size: size, flipped: false) { r in
            NSColor(red: 0.62, green: 0.42, blue: 0.27, alpha: 1).setFill()
            r.fill()
            for i in 0..<26 {
                let y = CGFloat(i) * 10 + CGFloat(sin(Double(i) * 1.7)) * 3
                let p = NSBezierPath()
                p.move(to: NSPoint(x: 0, y: y))
                p.curve(to: NSPoint(x: 512, y: y + 4), controlPoint1: NSPoint(x: 170, y: y + 8), controlPoint2: NSPoint(x: 340, y: y - 6))
                NSColor(red: 0.45, green: 0.29, blue: 0.17, alpha: 0.25 + 0.15 * CGFloat(i % 3)).setStroke()
                p.lineWidth = 1.5 + CGFloat(i % 4)
                p.stroke()
            }
            return true
        }
    }

    /// The laptop screen reuses the flat cat's animated screen art as a glowing texture.
    @MainActor func updateScreen(t: Double) {
        let art = Canvas { ctx, _ in
            var c = ctx
            CatScene(activity: self.activity, t: t).drawScreenContent(&c, CGRect(x: 0, y: 0, width: 64, height: 40))
        }
        .frame(width: 64, height: 40)
        let r = ImageRenderer(content: art)
        r.scale = 4
        if let img = r.nsImage {
            screenMaterial.diffuse.contents = img
        }
    }

    // MARK: - Per-frame animation

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        update(t: Date().timeIntervalSinceReferenceDate + timeOffset)
        // calm states don't need a high frame rate
        if let view = renderer as? SCNView {
            let fps = (activity == .sleeping || activity == .idle) ? 15 : 30
            if view.preferredFramesPerSecond != fps {
                DispatchQueue.main.async { view.preferredFramesPerSecond = fps }
            }
        }
    }

    func update(t: Double) {
        let dt = min(0.1, max(0, t - (lastT ?? t)))
        lastT = t
        var target = pose(for: activity, t: t)
        // mouse over: looks towards the cursor with ears up; click: happy wiggle with hearts
        if let hx = hoverX, pokeAge == nil {
            target.headYaw = Float(hx - 0.42) * 0.9
            target.headPitch = -0.06
            target.ear = -0.22
            target.blush = max(target.blush, 0.6)
            if [.open, .focused, .content, .sleep].contains(target.eyes) { target.eyes = .wide }
            target.look = SIMD2(Float(hx - 0.42) * 0.06, 0.01)
        }
        if let age = pokeAge {
            target.eyes = .happy
            target.mouth = .smile
            target.blush = 1
            target.headYaw = 0
            target.headRoll = Float(sin(age * 14)) * 0.12 * Float(1 - age / 1.8)
            target.jump = Float(abs(sin(age * 8))) * 0.14 * Float(1 - age / 1.8)
        }
        // ease every number towards its target, so poses blend instead of snapping
        let k = Float(1 - exp(-dt * 9))
        func ease(_ a: inout Float, _ b: Float) { a += (b - a) * k }
        func ease(_ a: inout SIMD3<Float>, _ b: SIMD3<Float>) { a += (b - a) * k }
        ease(&cur.headYaw, target.headYaw); ease(&cur.headPitch, target.headPitch); ease(&cur.headRoll, target.headRoll)
        ease(&cur.headDrop, target.headDrop); ease(&cur.lean, target.lean); ease(&cur.ear, target.ear)
        ease(&cur.leftPaw, target.leftPaw); ease(&cur.rightPaw, target.rightPaw)
        ease(&cur.blush, target.blush)
        ease(&cur.look.x, target.look.x); ease(&cur.look.y, target.look.y)
        cur.jump = target.jump  // jumps and shakes are already smooth curves
        cur.shake = target.shake
        cur.tailAmp += (target.tailAmp - cur.tailAmp) * Double(k)
        cur.tailSpeed = target.tailSpeed

        apply(target, t: t)
    }

    private func pose(for a: Activity, t: Double) -> Target {
        var p = Target()
        let typing = { (phase: Double) -> Float in Float(max(0, sin(phase))) * 0.07 }
        let keyR = v(0.5, 0.07, 0.0)   // left side of the keyboard, nearest the cat
        let keyR2 = v(0.62, 0.07, 0.06)
        let restL = v(0.0, 0.06, 0.45)
        switch a {
        case .coding, .working:
            p.eyes = .focused
            p.headYaw = 0.26; p.headPitch = 0.14
            let hop = Float(smoothstep(0.5 + 0.5 * sin(t * 3)))
            p.rightPaw = keyR + (keyR2 - keyR) * hop + v(0, typing(t * 16), 0)
            p.leftPaw = restL + v(0, typing(t * 16 + .pi) * 0.6, 0)
            p.tailSpeed = 3; p.tailAmp = 0.1
            p.lean = 0.06
        case .running:
            p.eyes = .wide; p.headYaw = 0.28; p.headPitch = 0.05; p.ear = -0.12
            p.rightPaw = keyR
        case .building:
            p.eyes = .focused; p.hat = true; p.headYaw = 0.25; p.headPitch = 0.1
            p.prop = .hammer
            p.leftPaw = v(-0.85, 0.65 + Float(abs(sin(t * 6))) * 0.25, 0.25)
            p.rightPaw = keyR + v(0, typing(t * 12), 0)
            p.tailSpeed = 4; p.tailAmp = 0.15
        case .testing:
            p.eyes = .open; p.headYaw = -0.2; p.headPitch = 0.02
            p.prop = .phone
            p.leftPaw = v(-0.75, 0.85, 0.35)
            p.look = SIMD2(-0.03, 0)
        case .reading:
            p.eyes = .focused; p.glasses = true; p.headYaw = 0.26; p.headPitch = 0.1
            p.look = SIMD2(Float(sin(t * 3)) * 0.03 + 0.02, -0.01)
            p.rightPaw = keyR
            p.tailSpeed = 1.2
        case .researching:
            p.eyes = .wide; p.glasses = true; p.headYaw = 0.12; p.headPitch = 0
            p.prop = .magnifier
            p.leftPaw = v(-0.62 + Float(sin(t * 1.4)) * 0.12, 0.95 + Float(cos(t * 1.4)) * 0.07, 0.55)
        case .planning:
            p.eyes = .focused; p.headYaw = 0.26; p.headPitch = 0.12
            p.rightPaw = keyR + v(0, typing(t * 5), 0)
        case .thinking:
            p.eyes = .open; p.headYaw = -0.15; p.headPitch = -0.22; p.headRoll = 0.14
            p.look = SIMD2(-0.03, 0.03)
            p.rightPaw = v(-0.12, 0.78, 0.48)
            p.tailSpeed = 0.8; p.tailAmp = 0.18
        case .delegating:
            p.eyes = .happy; p.mouth = .smile; p.headYaw = 0.05
            p.prop = .plane
            p.rightPaw = v(0.25, 1.05 + Float(sin(t * 5)) * 0.05, 0.3)
        case .asking:
            p.eyes = .wide; p.mouth = .open; p.headYaw = 0; p.headPitch = -0.05; p.headRoll = -0.08; p.ear = -0.15
            p.leftPaw = v(-1.0 + Float(sin(t * 9)) * 0.08, 1.35, 0.2)
            p.blush = 0.7
            p.jump = Float(abs(sin(t * 4))) * 0.06
        case .explaining:
            p.eyes = .open; p.mouth = .talk; p.headYaw = 0; p.headPitch = 0
            p.rightPaw = v(0.25, 0.75 + Float(sin(t * 4)) * 0.12, 0.45)
            p.look = .zero
        case .listening:
            p.eyes = .wide; p.mouth = .open; p.headYaw = 0; p.headPitch = -0.05; p.ear = -0.2
            p.blush = 0.55; p.look = .zero
        case .done:
            p.eyes = .happy; p.mouth = .smile; p.headYaw = 0; p.headPitch = -0.08
            let wiggle = Float(sin(t * 10)) * 0.06
            p.leftPaw = v(-0.95 + wiggle, 1.35, 0.2)
            p.rightPaw = v(0.3 - wiggle, 1.35, 0.2)
            p.jump = Float(abs(sin(t * 5))) * 0.22
            p.blush = 0.8; p.tailSpeed = 5; p.tailAmp = 0.2; p.blinks = false
        case .idle:
            p.eyes = .content; p.headYaw = 0.05; p.headPitch = 0
            p.prop = .mug
            let phase = t.truncatingRemainder(dividingBy: 6) / 6
            let up: Double = phase < 0.12 ? phase / 0.12 : phase < 0.32 ? 1 : phase < 0.44 ? 1 - (phase - 0.32) / 0.12 : 0
            let e = Float(smoothstep(up))
            p.leftPaw = v(-0.85 + 0.42 * e, 0.06 + 0.72 * e, 0.42 + 0.12 * e)
            p.headPitch = -0.12 * e
            p.tailSpeed = 0.9; p.blinks = false
        case .sleeping:
            p.eyes = .sleep; p.headYaw = 0.1; p.headPitch = 0.42; p.headRoll = -0.22; p.headDrop = 0.12
            p.ear = 0.35
            p.leftPaw = v(-0.42, 0.06, 0.42); p.rightPaw = v(-0.04, 0.06, 0.42)
            p.tailSpeed = 0.4; p.tailAmp = 0.05; p.blinks = false
        case .oops:
            p.eyes = .shocked; p.mouth = .worried; p.headYaw = 0; p.headPitch = -0.05; p.ear = 0.55
            p.leftPaw = v(-0.78, 1.15, 0.35); p.rightPaw = v(0.15, 1.15, 0.35)
            p.shake = Float(sin(t * 40)) * 0.015
            p.tailSpeed = 6; p.tailAmp = 0.06; p.blinks = false
        }
        return p
    }

    private func apply(_ target: Target, t: Double) {
        catRoot.simdPosition = v(cur.shake, cur.jump, 0)

        // squash & stretch while jumping, gentle breathing otherwise
        let breathe = Float(sin(t * 2.0)) * 0.012
        let stretch = target.jump > 0.01 ? Float(sin(t * 5 * 2)) * 0.04 : 0
        body.simdScale = v(1.06 - stretch * 0.5, 0.98 + breathe + stretch, 0.9 - stretch * 0.5)

        // head
        headPivot.simdPosition = v(catX, 0.8 - cur.headDrop + breathe * 0.5, -0.06)
        headPivot.simdOrientation = simd_quatf(angle: cur.headYaw, axis: v(0, 1, 0))
            * simd_quatf(angle: cur.headPitch, axis: v(1, 0, 0))
            * simd_quatf(angle: -cur.headRoll, axis: v(0, 0, 1))
        headPivot.simdPosition.x += cur.lean

        // ears (+ an occasional twitch)
        let twitch: Float = fract(t / 7) < 0.025 ? 0.25 : 0
        for (i, ear) in earPivots.enumerated() {
            let s: Float = i == 0 ? 1 : -1
            ear.simdEulerAngles = v(-0.1 - cur.ear * 0.5, 0, s * (0.28 + cur.ear) + (i == 0 ? twitch : 0))
            ear.isHidden = target.hat
        }

        // eyes: switching expression happens behind a quick blink
        if target.eyes != eyeKind { eyeKind = target.eyes; eyeSwitchAt = t }
        let switchBlink = t - eyeSwitchAt < 0.12
        let naturalBlink = target.blinks && fract(t / 4.3) < 0.03
        let blinking = switchBlink || naturalBlink
        openEyeGroup.isHidden = !([.open, .wide, .focused].contains(eyeKind)) || blinking
        happyEyes.isHidden = eyeKind != .happy
        closedEyes.isHidden = !(eyeKind == .sleep || eyeKind == .content || (blinking && [.open, .wide, .focused].contains(eyeKind)))
        shockedEyes.isHidden = eyeKind != .shocked
        let eyeScaleY: Float = eyeKind == .wide ? 1.45 : eyeKind == .focused ? 0.75 : 1.25
        let eyeScaleX: Float = eyeKind == .wide ? 1.15 : 1
        for (i, e) in openEyes.enumerated() {
            let baseX: Float = i == 0 ? -0.17 : 0.17
            e.simdPosition = v(baseX + cur.look.x, 0.035 + cur.look.y, 0.405)
            e.simdScale = v(eyeScaleX, eyeScaleY, 0.55)
            eyeHighlights[i].simdPosition = e.simdPosition + v(0.03, 0.045 * eyeScaleY / 1.25, 0.045)
        }

        // mouth
        catMouth.isHidden = target.mouth != .cat
        openMouth.isHidden = !(target.mouth == .open || target.mouth == .talk)
        smileMouth.isHidden = target.mouth != .smile
        worriedMouth.isHidden = target.mouth != .worried
        if target.mouth == .talk {
            openMouth.simdScale = v(1, 0.5 + Float(abs(sin(t * 11))) * 0.8, 1)
        } else {
            openMouth.simdScale = .one
        }
        for b in blush { b.opacity = CGFloat(cur.blush) }

        glasses.isHidden = !target.glasses
        hat.isHidden = !target.hat

        // arms from the shoulders to the paws
        let shoulderL = v(catX - 0.36, 0.64 + breathe, 0.12)
        let shoulderR = v(catX + 0.36, 0.64 + breathe, 0.12)
        limb(armL, from: shoulderL, to: cur.leftPaw)
        limb(armR, from: shoulderR, to: cur.rightPaw)
        pawL.simdPosition = cur.leftPaw
        pawR.simdPosition = cur.rightPaw

        // tail: a chain of spheres along a swaying curve
        for (i, seg) in tail.enumerated() {
            let s = Double(i) / Double(tail.count - 1)
            let sway = sin(t * cur.tailSpeed - s * 2.2) * cur.tailAmp * s * 3
            seg.simdPosition = v(catX - 0.3 - Float(0.55 * s + sway * 0.6),
                                 0.12 + Float(0.72 * pow(s, 1.15)),
                                 -0.5 + Float(0.12 * s + sway * 0.4))
        }

        // props
        for p in [mug, magnifier, phone, hammer, plane] { p.isHidden = true }
        switch target.prop {
        case .mug:
            mug.isHidden = false
            mug.simdPosition = cur.leftPaw + v(0.02, -0.05, 0.05)
        case .magnifier:
            magnifier.isHidden = false
            magnifier.simdPosition = cur.leftPaw + v(0.04, 0, 0.05)
            magnifier.simdEulerAngles = v(0, 0, -0.4)
        case .phone:
            phone.isHidden = false
            phone.simdPosition = cur.leftPaw + v(0.02, -0.05, 0.08)
            phone.simdEulerAngles = v(0, 0.4, 0)
        case .hammer:
            hammer.isHidden = false
            hammer.simdPosition = cur.leftPaw + v(0, -0.05, 0.05)
            hammer.simdEulerAngles = v(0, 0, 0.5 - Float(abs(sin(t * 6))) * 0.9)
        case .plane:
            plane.isHidden = false
            let f = fract(t * 0.6)
            plane.simdPosition = cur.rightPaw + v(Float(f) * 1.2, Float(f) * 0.6, 0)
            plane.simdEulerAngles = v(0.3, -0.4, 0.25 + Float(sin(t * 4)) * 0.1)
            plane.opacity = CGFloat(1 - f)
        case .none: break
        }

        effects(target, t: t)

        // plant sways a little
        for i in 0..<3 {
            scene.rootNode.childNode(withName: "leaf\(i)", recursively: false)?.eulerAngles.z = CGFloat(-[-0.45, 0.0, 0.45][i] + sin(t + Double(i)) * 0.06)
        }

        // refresh the laptop screen ~6 times a second (a dark screen while asleep needs no refresh)
        if (activity != .sleeping && t - screenUpdatedAt > 0.16) || activityChanged {
            screenUpdatedAt = t
            activityChanged = false
            DispatchQueue.main.async { self.updateScreen(t: t) }
        }
    }

    private func limb(_ node: SCNNode, from a: SIMD3<Float>, to b: SIMD3<Float>) {
        let d = b - a
        let len = max(simd_length(d), 0.01)
        node.simdPosition = (a + b) / 2
        node.simdScale = v(1, len / 0.5 * 0.82, 1)
        node.simdOrientation = simd_quatf(from: v(0, 1, 0), to: d / len)
    }

    private func headWorld(_ local: SIMD3<Float>) -> SIMD3<Float> {
        head.simdConvertPosition(local, to: nil)
    }

    private func effects(_ target: Target, t: Double) {
        let a = activity
        // Z Z Z
        for (i, z) in zzz.enumerated() {
            z.isHidden = a != .sleeping
            guard a == .sleeping else { continue }
            let ph = fract(t * 0.33 + Double(i) / 3)
            z.simdPosition = headWorld(v(0.45, 0.35, 0.1)) + v(Float(ph) * 0.35, Float(ph) * 0.6, 0)
            let s = Float(0.6 + ph * 0.8)
            z.simdScale = v(s, s, s)
            z.opacity = CGFloat(1 - ph)
            z.simdEulerAngles = v(0, 0, Float(sin(t * 2 + Double(i))) * 0.2)
        }
        // ? and !
        question.isHidden = a != .asking
        if a == .asking {
            question.simdPosition = headWorld(v(0.55, 0.45, 0)) + v(0, Float(sin(t * 5)) * 0.05, 0)
            question.simdEulerAngles = v(0, Float(sin(t * 2)) * 0.5, 0)
        }
        exclaim.isHidden = a != .listening
        if a == .listening {
            exclaim.simdPosition = headWorld(v(0.42, 0.5, 0.1)) + v(0, Float(sin(t * 6)) * 0.04, 0)
            exclaim.simdEulerAngles = v(0, Float(t * 2).truncatingRemainder(dividingBy: 2 * .pi), 0)
        }
        // thought bubble
        thought.isHidden = a != .thinking
        if a == .thinking {
            let on = Int(t * 3) % 4
            for (i, d) in thoughtDots.enumerated() { d.opacity = on > i ? 1 : 0.25 }
            thought.simdPosition = v(0, Float(sin(t * 1.5)) * 0.03, 0)
        }
        // confetti + hearts
        for (i, c) in confetti.enumerated() {
            c.isHidden = a != .done
            guard a == .done else { continue }
            let seed = Double(i) * 12.9898
            let ph = fract(t * 0.45 + fract(sin(seed) * 437.5))
            c.simdPosition = v(Float(fract(sin(seed * 1.7) * 921.3)) * 3.2 - 1.45, 2.4 - Float(ph) * 2.4, Float(fract(sin(seed * 2.3) * 53.1)) * 0.8 - 0.1)
            c.simdEulerAngles = v(Float(ph * 9 + seed), Float(ph * 7), Float(ph * 5))
        }
        for (i, h) in hearts.enumerated() {
            let showHearts = a == .done || pokeAge != nil
            h.isHidden = !showHearts
            guard showHearts else { continue }
            let ph = fract(t * 0.55 + Double(i) / 3)
            h.simdPosition = headWorld(v(-0.4 + Float(i) * 0.4, 0.55, 0.2)) + v(0, Float(ph) * 0.5, 0)
            let s = Float(0.8 + ph * 0.6)
            h.simdScale = v(s, s, s)
            h.opacity = CGFloat(1 - ph)
            h.simdEulerAngles = v(0, Float(t * 2 + Double(i)), 0)
        }
        // code symbols floating up from the laptop
        for (i, n) in codeBits.enumerated() {
            n.isHidden = a != .coding
            guard a == .coding else { continue }
            let ph = fract(t * 0.7 + Double(i) * 0.25)
            n.simdPosition = v(0.55 + Float(i) * 0.15 + Float(sin(t * 2 + Double(i))) * 0.05, 0.9 + Float(ph) * 0.9, 0.2)
            n.opacity = CGFloat(ph < 0.15 ? ph / 0.15 : 1 - ph)
        }
        // sweat drop
        sweat.isHidden = a != .oops
        if a == .oops {
            let ph = fract(t * 1.2)
            sweat.simdPosition = v(0.42, 0.25 - Float(ph) * 0.25, 0.3)
            sweat.opacity = CGFloat(1 - ph * 0.6)
        }
    }

    // MARK: - Snapshot (for previews)

    @MainActor func snapshot(size: CGSize, t: Double) -> NSImage {
        // settle the eased pose, then render one frame offscreen
        lastT = t - 2
        for i in 0...60 { update(t: t - 2 + Double(i) / 30) }
        updateScreen(t: t)
        let r = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        r.scene = scene
        r.pointOfView = cameraNode
        r.autoenablesDefaultLighting = false
        return r.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
    }
}

// MARK: - SwiftUI view

/// SceneKit view whose clicks still let you drag the floating window.
final class DraggableSCNView: SCNView {
    override var mouseDownCanMoveWindow: Bool { true }
    /// Let the window's own view handle clicks, hover and drags.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

struct Cat3DView: NSViewRepresentable {
    let activity: Activity
    var fur: CatColor = .orange
    var timeOffset: Double = 0
    var pokedAt: Date? = nil
    var hoverX: CGFloat? = nil

    func makeCoordinator() -> Cat3DController { Cat3DController() }

    func makeNSView(context: Context) -> SCNView {
        let view = DraggableSCNView(frame: .zero)
        view.scene = context.coordinator.scene
        view.pointOfView = context.coordinator.cameraNode
        view.delegate = context.coordinator
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 30
        view.rendersContinuously = true
        view.isPlaying = true
        view.allowsCameraControl = false
        view.autoenablesDefaultLighting = false
        return view
    }

    func updateNSView(_ view: SCNView, context: Context) {
        let c = context.coordinator
        c.activity = activity
        c.fur = fur
        c.timeOffset = timeOffset
        c.pokedAt = pokedAt
        c.hoverX = hoverX
    }
}
