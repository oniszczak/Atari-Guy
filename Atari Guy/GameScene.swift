//
//  GameScene.swift
//  Atari Guy
//
//  Created by ALEKSANDER ONISZCZAK on 2026-08-12.
//

import SceneKit
import UIKit

/// Builds and runs the 3D "80s world": a neon grid floor, retro striped sun,
/// wireframe pyramid mountains, palm trees, glowing arcade buildings — and a
/// blocky guy in an Atari t-shirt who walks around in it.
final class GameScene: NSObject, SCNSceneRendererDelegate {

    let scene = SCNScene()

    /// Movement input from the virtual joystick, set by the view controller.
    /// x is right/left, y is forward/back (up on the stick). Length 0...1.
    var moveInput = CGPoint.zero

    private let playerNode = SCNNode()
    private let cameraNode = SCNNode()

    private var leftArm = SCNNode()
    private var rightArm = SCNNode()
    private var leftLeg = SCNNode()
    private var rightLeg = SCNNode()
    private var torsoGroup = SCNNode()

    private var lastUpdateTime: TimeInterval = 0
    private var walkPhase: Float = 0
    private var swingAmplitude: Float = 0
    private var currentHeading: Float = .pi   // start facing the camera so the shirt shows

    private let walkSpeed: Float = 4.5
    private let worldLimit: Float = 45

    // MARK: - Palette

    private let neonPink = UIColor(red: 1.00, green: 0.16, blue: 0.72, alpha: 1)
    private let neonCyan = UIColor(red: 0.22, green: 0.95, blue: 1.00, alpha: 1)
    private let neonOrange = UIColor(red: 1.00, green: 0.55, blue: 0.15, alpha: 1)
    private let atariRed = UIColor(red: 0.88, green: 0.12, blue: 0.14, alpha: 1)
    private let skinColor = UIColor(red: 1.00, green: 0.85, blue: 0.70, alpha: 1)

    // MARK: - Setup

    override init() {
        super.init()
        setupSkyAndFog()
        setupLights()
        setupFloor()
        addSun()
        addPyramidMountains()
        addPalmTrees()
        addBuildings()
        addNeonSigns()
        buildPlayer()
        setupCamera()
    }

    private func setupSkyAndFog() {
        // Equirectangular gradient: dark purple zenith down to a hot pink horizon.
        let sky = drawnImage(size: CGSize(width: 1024, height: 512)) { ctx, size in
            let colors = [
                UIColor(red: 0.02, green: 0.00, blue: 0.08, alpha: 1).cgColor,
                UIColor(red: 0.13, green: 0.02, blue: 0.25, alpha: 1).cgColor,
                UIColor(red: 1.00, green: 0.37, blue: 0.54, alpha: 1).cgColor,
                UIColor(red: 0.10, green: 0.02, blue: 0.18, alpha: 1).cgColor
            ]
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                      colors: colors as CFArray,
                                      locations: [0.0, 0.32, 0.5, 0.55])!
            ctx.drawLinearGradient(gradient,
                                   start: .zero,
                                   end: CGPoint(x: 0, y: size.height),
                                   options: [.drawsAfterEndLocation])
        }
        scene.background.contents = sky

        scene.fogColor = UIColor(red: 1.00, green: 0.37, blue: 0.54, alpha: 1)
        scene.fogStartDistance = 55
        scene.fogEndDistance = 190
    }

    private func setupLights() {
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light!.type = .ambient
        ambient.light!.color = UIColor(red: 0.45, green: 0.35, blue: 0.60, alpha: 1)
        scene.rootNode.addChildNode(ambient)

        let key = SCNNode()
        key.light = SCNLight()
        key.light!.type = .directional
        key.light!.color = UIColor(red: 1.0, green: 0.80, blue: 0.75, alpha: 1)
        key.light!.castsShadow = true
        key.light!.shadowColor = UIColor(white: 0, alpha: 0.5)
        key.light!.shadowRadius = 6
        key.eulerAngles = SCNVector3(-Float.pi / 3.2, Float.pi * 0.9, 0)
        scene.rootNode.addChildNode(key)
    }

    private func setupFloor() {
        // Tileable neon grid cell: pink lines along the edges of a dark tile.
        let tile = drawnImage(size: CGSize(width: 128, height: 128)) { ctx, size in
            UIColor(red: 0.05, green: 0.01, blue: 0.12, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            // Soft glow bands under the lines.
            self.neonPink.withAlphaComponent(0.30).setFill()
            for band in [CGRect(x: 0, y: 0, width: size.width, height: 7),
                         CGRect(x: 0, y: size.height - 7, width: size.width, height: 7),
                         CGRect(x: 0, y: 0, width: 7, height: size.height),
                         CGRect(x: size.width - 7, y: 0, width: 7, height: size.height)] {
                ctx.fill(band)
            }
            self.neonPink.setFill()
            for line in [CGRect(x: 0, y: 0, width: size.width, height: 2.5),
                         CGRect(x: 0, y: size.height - 2.5, width: size.width, height: 2.5),
                         CGRect(x: 0, y: 0, width: 2.5, height: size.height),
                         CGRect(x: size.width - 2.5, y: 0, width: 2.5, height: size.height)] {
                ctx.fill(line)
            }
        }

        let plane = SCNPlane(width: 400, height: 400)
        let material = SCNMaterial()
        material.diffuse.contents = tile
        material.diffuse.wrapS = .repeat
        material.diffuse.wrapT = .repeat
        // One grid cell every 2 meters across the 400 m plane.
        material.diffuse.contentsTransform = SCNMatrix4MakeScale(200, 200, 1)
        material.emission.contents = tile
        material.emission.intensity = 0.35
        material.lightingModel = .lambert
        plane.firstMaterial = material

        let floor = SCNNode(geometry: plane)
        floor.eulerAngles.x = -.pi / 2
        scene.rootNode.addChildNode(floor)
    }

    private func addSun() {
        // Retro sun: yellow-to-pink disc with transparent scanline slits.
        let sunImage = drawnImage(size: CGSize(width: 512, height: 512)) { ctx, size in
            let circle = CGRect(x: 16, y: 16, width: 480, height: 480)
            ctx.addEllipse(in: circle)
            ctx.clip()
            let colors = [
                UIColor(red: 1.00, green: 0.92, blue: 0.35, alpha: 1).cgColor,
                UIColor(red: 1.00, green: 0.55, blue: 0.30, alpha: 1).cgColor,
                UIColor(red: 1.00, green: 0.20, blue: 0.60, alpha: 1).cgColor
            ]
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                      colors: colors as CFArray,
                                      locations: [0, 0.55, 1])!
            ctx.drawLinearGradient(gradient,
                                   start: CGPoint(x: 0, y: 16),
                                   end: CGPoint(x: 0, y: 496),
                                   options: [])
            // Horizontal slits, wider toward the bottom.
            var y: CGFloat = 300
            var slit: CGFloat = 8
            while y < 500 {
                ctx.clear(CGRect(x: 0, y: y, width: size.width, height: slit))
                y += slit + 26
                slit += 5
            }
        }

        let plane = SCNPlane(width: 55, height: 55)
        let material = SCNMaterial()
        material.diffuse.contents = sunImage
        material.emission.contents = sunImage
        material.lightingModel = .constant
        material.isDoubleSided = true
        plane.firstMaterial = material

        let sun = SCNNode(geometry: plane)
        sun.position = SCNVector3(0, 17, -95)
        scene.rootNode.addChildNode(sun)
    }

    private func addPyramidMountains() {
        let placements: [(x: Float, z: Float, s: Float, color: UIColor)] = [
            (-55, -85, 1.3, neonPink), (-25, -95, 1.0, neonCyan),
            (30, -92, 1.1, neonPink), (60, -80, 1.4, neonCyan),
            (-85, -50, 1.2, neonPink), (85, -45, 1.0, neonOrange)
        ]
        for p in placements {
            let pyramid = SCNPyramid(width: 34, height: 26, length: 34)
            let material = SCNMaterial()
            material.diffuse.contents = UIColor.black
            material.emission.contents = p.color
            material.fillMode = .lines
            material.isDoubleSided = true
            material.lightingModel = .constant
            pyramid.firstMaterial = material
            let node = SCNNode(geometry: pyramid)
            node.position = SCNVector3(p.x, 0, p.z)
            node.scale = SCNVector3(p.s, p.s, p.s)
            scene.rootNode.addChildNode(node)
        }
    }

    private func addPalmTrees() {
        let spots: [(Float, Float)] = [
            (-8, -12), (9, -16), (-16, 6), (18, 10), (-24, -25),
            (26, -28), (-34, 18), (36, 22), (12, 30), (-12, 34),
            (-38, -8), (40, -6), (22, -40), (-20, -42)
        ]
        for (x, z) in spots {
            let palm = makePalmTree()
            palm.position = SCNVector3(x, 0, z)
            palm.eulerAngles.y = Float.random(in: 0 ..< .pi * 2)
            scene.rootNode.addChildNode(palm)
        }
    }

    private func makePalmTree() -> SCNNode {
        let tree = SCNNode()

        let trunk = SCNCylinder(radius: 0.16, height: 4.2)
        trunk.firstMaterial?.diffuse.contents = UIColor(red: 0.45, green: 0.30, blue: 0.18, alpha: 1)
        let trunkNode = SCNNode(geometry: trunk)
        trunkNode.position.y = 2.1
        tree.addChildNode(trunkNode)

        let frondGeometry = SCNBox(width: 2.3, height: 0.07, length: 0.5, chamferRadius: 0.03)
        frondGeometry.firstMaterial?.diffuse.contents = UIColor(red: 0.10, green: 0.65, blue: 0.35, alpha: 1)
        frondGeometry.firstMaterial?.emission.contents = UIColor(red: 0.0, green: 0.18, blue: 0.08, alpha: 1)
        for i in 0 ..< 6 {
            let frond = SCNNode()
            frond.position.y = 4.2
            frond.eulerAngles.y = Float(i) * (.pi / 3)
            let blade = SCNNode(geometry: frondGeometry)
            blade.position.x = 1.0
            blade.eulerAngles.z = -0.45
            frond.addChildNode(blade)
            tree.addChildNode(frond)
        }
        return tree
    }

    private func addBuildings() {
        let placements: [(x: Float, z: Float, w: CGFloat, h: CGFloat, color: UIColor)] = [
            (-30, -55, 8, 16, neonCyan), (-14, -60, 10, 22, neonPink),
            (6, -58, 9, 18, neonOrange), (24, -56, 8, 26, neonCyan),
            (40, -50, 10, 14, neonPink), (-48, -38, 9, 20, neonOrange),
            (-52, 10, 8, 15, neonCyan), (52, 6, 9, 19, neonPink),
            (-40, 44, 10, 17, neonPink), (34, 48, 8, 21, neonCyan)
        ]
        for p in placements {
            let building = makeBuilding(width: p.w, height: p.h, color: p.color)
            building.position = SCNVector3(p.x, Float(p.h) / 2, p.z)
            scene.rootNode.addChildNode(building)
        }
    }

    private func makeBuilding(width: CGFloat, height: CGFloat, color: UIColor) -> SCNNode {
        let windows = drawnImage(size: CGSize(width: 128, height: 256)) { ctx, size in
            UIColor(red: 0.04, green: 0.04, blue: 0.09, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            color.setFill()
            for row in 0 ..< 10 {
                for col in 0 ..< 5 {
                    guard Int.random(in: 0 ..< 10) < 6 else { continue }
                    ctx.fill(CGRect(x: 10 + col * 24, y: 10 + row * 24, width: 14, height: 14))
                }
            }
        }
        let box = SCNBox(width: width, height: height, length: width, chamferRadius: 0)
        let side = SCNMaterial()
        side.diffuse.contents = windows
        side.emission.contents = windows
        side.emission.intensity = 0.9
        let roof = SCNMaterial()
        roof.diffuse.contents = UIColor(red: 0.05, green: 0.05, blue: 0.10, alpha: 1)
        box.materials = [side, side, side, side, roof, roof]
        return SCNNode(geometry: box)
    }

    private func addNeonSigns() {
        let atari = makeNeonText("ATARI", color: atariRed, size: 7)
        atari.position = SCNVector3(-4, 24, -61)
        scene.rootNode.addChildNode(atari)

        let arcade = makeNeonText("ARCADE", color: neonCyan, size: 3)
        arcade.position = SCNVector3(-52, 16.5, 6.5)
        scene.rootNode.addChildNode(arcade)
    }

    private func makeNeonText(_ string: String, color: UIColor, size: CGFloat) -> SCNNode {
        let text = SCNText(string: string, extrusionDepth: size * 0.2)
        text.font = UIFont(name: "Futura-CondensedExtraBold", size: size)
            ?? UIFont.systemFont(ofSize: size, weight: .heavy)
        text.flatness = 0.1
        let material = SCNMaterial()
        material.diffuse.contents = UIColor.black
        material.emission.contents = color
        material.lightingModel = .constant
        text.firstMaterial = material

        let node = SCNNode(geometry: text)
        let (minBound, maxBound) = node.boundingBox
        node.pivot = SCNMatrix4MakeTranslation((minBound.x + maxBound.x) / 2,
                                               (minBound.y + maxBound.y) / 2,
                                               0)
        // Slow neon pulse.
        let dim = SCNAction.customAction(duration: 0.9) { pulsed, t in
            pulsed.geometry?.firstMaterial?.emission.intensity = 1.0 - 0.35 * CGFloat(t / 0.9)
        }
        let bright = SCNAction.customAction(duration: 0.9) { pulsed, t in
            pulsed.geometry?.firstMaterial?.emission.intensity = 0.65 + 0.35 * CGFloat(t / 0.9)
        }
        node.runAction(.repeatForever(.sequence([dim, bright])))
        return node
    }

    // MARK: - Player

    private func buildPlayer() {
        let skin = SCNMaterial()
        skin.diffuse.contents = skinColor

        // Torso, head, and hair bob slightly while walking, so group them.
        torsoGroup = SCNNode()
        playerNode.addChildNode(torsoGroup)

        let torso = SCNBox(width: 0.72, height: 0.85, length: 0.36, chamferRadius: 0.04)
        let shirtFront = SCNMaterial()
        shirtFront.diffuse.contents = shirtTexture()
        let shirtPlain = SCNMaterial()
        shirtPlain.diffuse.contents = UIColor(white: 0.07, alpha: 1)
        torso.materials = [shirtFront, shirtPlain, shirtPlain, shirtPlain, shirtPlain, shirtPlain]
        let torsoNode = SCNNode(geometry: torso)
        torsoNode.position.y = 1.20
        torsoGroup.addChildNode(torsoNode)

        let head = SCNBox(width: 0.5, height: 0.5, length: 0.5, chamferRadius: 0.06)
        let face = SCNMaterial()
        face.diffuse.contents = faceTexture()
        head.materials = [face, skin, skin, skin, skin, skin]
        let headNode = SCNNode(geometry: head)
        headNode.position.y = 1.93
        torsoGroup.addChildNode(headNode)

        let hair = SCNBox(width: 0.54, height: 0.16, length: 0.54, chamferRadius: 0.04)
        hair.firstMaterial?.diffuse.contents = UIColor(red: 0.25, green: 0.16, blue: 0.08, alpha: 1)
        let hairNode = SCNNode(geometry: hair)
        hairNode.position.y = 2.20
        torsoGroup.addChildNode(hairNode)

        // Arms: black sleeve on top, skin below, pivoting at the shoulder.
        let sleeve = drawnImage(size: CGSize(width: 64, height: 64)) { ctx, size in
            self.skinColor.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIColor(white: 0.07, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.4))
        }
        func makeArm(x: Float) -> SCNNode {
            let geometry = SCNBox(width: 0.18, height: 0.68, length: 0.18, chamferRadius: 0.03)
            geometry.firstMaterial?.diffuse.contents = sleeve
            let arm = SCNNode(geometry: geometry)
            arm.pivot = SCNMatrix4MakeTranslation(0, 0.34, 0)
            arm.position = SCNVector3(x, 1.55, 0)
            playerNode.addChildNode(arm)
            return arm
        }
        leftArm = makeArm(x: -0.46)
        rightArm = makeArm(x: 0.46)

        // Legs: blue jeans with white sneakers, pivoting at the hip.
        func makeLeg(x: Float) -> SCNNode {
            let geometry = SCNBox(width: 0.24, height: 0.78, length: 0.26, chamferRadius: 0.03)
            geometry.firstMaterial?.diffuse.contents = UIColor(red: 0.16, green: 0.28, blue: 0.55, alpha: 1)
            let leg = SCNNode(geometry: geometry)
            leg.pivot = SCNMatrix4MakeTranslation(0, 0.39, 0)
            leg.position = SCNVector3(x, 0.78, 0)

            let shoe = SCNBox(width: 0.26, height: 0.13, length: 0.40, chamferRadius: 0.04)
            shoe.firstMaterial?.diffuse.contents = UIColor(white: 0.92, alpha: 1)
            let shoeNode = SCNNode(geometry: shoe)
            shoeNode.position = SCNVector3(0, -0.36, 0.06)
            leg.addChildNode(shoeNode)

            playerNode.addChildNode(leg)
            return leg
        }
        leftLeg = makeLeg(x: -0.17)
        rightLeg = makeLeg(x: 0.17)

        playerNode.eulerAngles.y = currentHeading
        scene.rootNode.addChildNode(playerNode)
    }

    /// Black t-shirt with the red Atari "Fuji" logo and wordmark.
    private func shirtTexture() -> UIImage {
        drawnImage(size: CGSize(width: 512, height: 512)) { ctx, size in
            UIColor(white: 0.07, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            self.atariRed.setFill()

            // Center bar of the Fuji logo.
            UIBezierPath(roundedRect: CGRect(x: 243, y: 120, width: 26, height: 150),
                         cornerRadius: 6).fill()

            // Left prong: straight at the top, flaring out at the bottom.
            let prong = UIBezierPath()
            prong.move(to: CGPoint(x: 221, y: 120))
            prong.addLine(to: CGPoint(x: 247 - 26, y: 120))
            prong.move(to: CGPoint(x: 221, y: 120))
            prong.removeAllPoints()
            prong.move(to: CGPoint(x: 209, y: 120))
            prong.addLine(to: CGPoint(x: 235, y: 120))
            prong.addLine(to: CGPoint(x: 235, y: 198))
            prong.addQuadCurve(to: CGPoint(x: 206, y: 270), controlPoint: CGPoint(x: 235, y: 244))
            prong.addLine(to: CGPoint(x: 156, y: 270))
            prong.addQuadCurve(to: CGPoint(x: 209, y: 198), controlPoint: CGPoint(x: 209, y: 244))
            prong.close()
            prong.fill()

            // Right prong: mirror of the left around the center line.
            ctx.saveGState()
            ctx.translateBy(x: size.width, y: 0)
            ctx.scaleBy(x: -1, y: 1)
            prong.fill()
            ctx.restoreGState()

            let font = UIFont(name: "Futura-CondensedExtraBold", size: 64)
                ?? UIFont.systemFont(ofSize: 64, weight: .heavy)
            let word = NSAttributedString(string: "ATARI", attributes: [
                .font: font,
                .foregroundColor: self.atariRed,
                .kern: 6
            ])
            let textSize = word.size()
            word.draw(at: CGPoint(x: (size.width - textSize.width) / 2, y: 296))
        }
    }

    /// Face with 80s shades and a smile.
    private func faceTexture() -> UIImage {
        drawnImage(size: CGSize(width: 256, height: 256)) { ctx, size in
            self.skinColor.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            UIColor(white: 0.05, alpha: 1).setFill()
            UIBezierPath(roundedRect: CGRect(x: 56, y: 88, width: 62, height: 40), cornerRadius: 10).fill()
            UIBezierPath(roundedRect: CGRect(x: 138, y: 88, width: 62, height: 40), cornerRadius: 10).fill()
            ctx.fill(CGRect(x: 114, y: 98, width: 28, height: 9))   // bridge
            ctx.fill(CGRect(x: 20, y: 98, width: 40, height: 8))    // temple arms
            ctx.fill(CGRect(x: 196, y: 98, width: 40, height: 8))

            let smile = UIBezierPath(arcCenter: CGPoint(x: 128, y: 156), radius: 34,
                                     startAngle: .pi * 0.15, endAngle: .pi * 0.85, clockwise: true)
            smile.lineWidth = 8
            smile.lineCapStyle = .round
            UIColor(red: 0.55, green: 0.25, blue: 0.20, alpha: 1).setStroke()
            smile.stroke()
        }
    }

    // MARK: - Camera

    private func setupCamera() {
        let camera = SCNCamera()
        camera.zFar = 400
        camera.fieldOfView = 58
        camera.wantsHDR = true
        camera.bloomIntensity = 0.9
        camera.bloomThreshold = 0.6
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 4.6, 8)
        cameraNode.look(at: SCNVector3(0, 1.4, 0))
        scene.rootNode.addChildNode(cameraNode)
    }

    // MARK: - Game loop

    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let dt = lastUpdateTime == 0 ? 0 : Float(min(time - lastUpdateTime, 1.0 / 20.0))
        lastUpdateTime = time

        let input = moveInput
        let magnitude = min(1, Float(hypot(input.x, input.y)))

        if magnitude > 0.05 {
            // Stick up = away from the camera (-Z), stick right = +X.
            var dx = Float(input.x)
            var dz = Float(-input.y)
            let length = sqrtf(dx * dx + dz * dz)
            dx /= length
            dz /= length

            var position = playerNode.position
            position.x = max(-worldLimit, min(worldLimit, position.x + dx * walkSpeed * magnitude * dt))
            position.z = max(-worldLimit, min(worldLimit, position.z + dz * walkSpeed * magnitude * dt))
            playerNode.position = position

            // Turn smoothly toward the direction of travel (forward is -Z).
            let targetHeading = atan2f(-dx, -dz)
            var diff = targetHeading - currentHeading
            diff = atan2f(sinf(diff), cosf(diff))
            currentHeading += diff * min(1, dt * 10)
            playerNode.eulerAngles.y = currentHeading

            walkPhase += dt * 11 * magnitude
            swingAmplitude = min(1, swingAmplitude + dt * 6)
        } else {
            swingAmplitude = max(0, swingAmplitude - dt * 6)
        }

        // Swing limbs (opposite arm and leg together) and bob the torso.
        let swing = sinf(walkPhase) * 0.75 * swingAmplitude
        leftLeg.eulerAngles.x = swing
        rightLeg.eulerAngles.x = -swing
        leftArm.eulerAngles.x = -swing
        rightArm.eulerAngles.x = swing
        torsoGroup.position.y = abs(sinf(walkPhase)) * 0.06 * swingAmplitude

        // Chase camera: ease toward a fixed offset behind the player.
        let target = playerNode.position
        let desired = SCNVector3(target.x, target.y + 4.6, target.z + 8)
        let blend = 1 - expf(-dt * 5)
        cameraNode.position = SCNVector3(
            cameraNode.position.x + (desired.x - cameraNode.position.x) * blend,
            cameraNode.position.y + (desired.y - cameraNode.position.y) * blend,
            cameraNode.position.z + (desired.z - cameraNode.position.z) * blend
        )
        cameraNode.look(at: SCNVector3(target.x, target.y + 1.4, target.z))
    }

    // MARK: - Drawing helper

    private func drawnImage(size: CGSize, draw: @escaping (CGContext, CGSize) -> Void) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { context in
            draw(context.cgContext, size)
        }
    }
}
