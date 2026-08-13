//
//  GameViewController.swift
//  Atari Guy
//
//  Created by ALEKSANDER ONISZCZAK on 2026-08-12.
//

import UIKit
import SceneKit

class GameViewController: UIViewController {

    private var gameScene: GameScene!

    // Virtual joystick: appears wherever the player touches.
    private let joystickBase = UIView()
    private let joystickKnob = UIView()
    private var joystickCenter = CGPoint.zero
    private var joystickTouch: UITouch?
    private let joystickRadius: CGFloat = 55

    override func viewDidLoad() {
        super.viewDidLoad()

        let scnView = self.view as! SCNView
        gameScene = GameScene()
        scnView.scene = gameScene.scene
        scnView.delegate = gameScene
        scnView.isPlaying = true
        scnView.antialiasingMode = .multisampling4X
        scnView.backgroundColor = .black

        setupJoystickViews()
        showInstructionLabel()
    }

    private func setupJoystickViews() {
        joystickBase.frame = CGRect(x: 0, y: 0, width: joystickRadius * 2, height: joystickRadius * 2)
        joystickBase.layer.cornerRadius = joystickRadius
        joystickBase.layer.borderWidth = 2
        joystickBase.layer.borderColor = UIColor(white: 1, alpha: 0.5).cgColor
        joystickBase.backgroundColor = UIColor(white: 1, alpha: 0.08)
        joystickBase.isUserInteractionEnabled = false
        joystickBase.isHidden = true
        view.addSubview(joystickBase)

        joystickKnob.frame = CGRect(x: 0, y: 0, width: 44, height: 44)
        joystickKnob.layer.cornerRadius = 22
        joystickKnob.backgroundColor = UIColor(red: 1.0, green: 0.16, blue: 0.72, alpha: 0.75)
        joystickKnob.isUserInteractionEnabled = false
        joystickKnob.isHidden = true
        view.addSubview(joystickKnob)
    }

    private func showInstructionLabel() {
        let label = UILabel()
        label.text = "DRAG TO WALK"
        label.font = UIFont(name: "Menlo-Bold", size: 17)
        label.textColor = UIColor(red: 0.22, green: 0.95, blue: 1.0, alpha: 1)
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24)
        ])
        UIView.animate(withDuration: 1.0, delay: 5.0) {
            label.alpha = 0
        } completion: { _ in
            label.removeFromSuperview()
        }
    }

    // MARK: - Touch joystick

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard joystickTouch == nil, let touch = touches.first else { return }
        joystickTouch = touch
        joystickCenter = touch.location(in: view)
        joystickBase.center = joystickCenter
        joystickKnob.center = joystickCenter
        joystickBase.isHidden = false
        joystickKnob.isHidden = false
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = joystickTouch, touches.contains(touch) else { return }
        let location = touch.location(in: view)
        var dx = location.x - joystickCenter.x
        var dy = location.y - joystickCenter.y
        let distance = hypot(dx, dy)
        if distance > joystickRadius {
            dx *= joystickRadius / distance
            dy *= joystickRadius / distance
        }
        joystickKnob.center = CGPoint(x: joystickCenter.x + dx, y: joystickCenter.y + dy)
        // Screen y grows downward; stick up should mean forward.
        gameScene.moveInput = CGPoint(x: dx / joystickRadius, y: -dy / joystickRadius)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        endJoystick(for: touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        endJoystick(for: touches)
    }

    private func endJoystick(for touches: Set<UITouch>) {
        guard let touch = joystickTouch, touches.contains(touch) else { return }
        joystickTouch = nil
        gameScene.moveInput = .zero
        joystickBase.isHidden = true
        joystickKnob.isHidden = true
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        if UIDevice.current.userInterfaceIdiom == .phone {
            return .allButUpsideDown
        } else {
            return .all
        }
    }

    override var prefersStatusBarHidden: Bool {
        return true
    }
}
