//
//  NotesTextView.swift
//  SlidePilot
//
//  Created by Pascal Braband on 24.05.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Cocoa

class NotesTextView: NSTextView {
    
    var responderDelegate: TextViewResponderDelegate?
    private var embeddedFontSize: CGFloat = 18
    
    
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }
    
    
    override init(frame frameRect: NSRect, textContainer container: NSTextContainer?) {
        super.init(frame: frameRect, textContainer: container)
        setup()
    }
    
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }
    
    
    func setup() {
        self.isRichText = true
        self.importsGraphics = false
        self.allowsUndo = true
        
        // Subscribe to changes (where content should be changed)
        DocumentController.subscribeNewNotes(target: self, action: #selector(reloadContent))
        DocumentController.subscribeDidOpenNotes(target: self, action: #selector(reloadContent))
        DocumentController.subscribeDidOpenDocument(target: self, action: #selector(documentDidChange(_:)))
        DisplayController.subscribeNotesMode(target: self, action: #selector(reloadContent))
        PageController.subscribe(target: self, action: #selector(reloadContent))
        
        // Subscribe to format changes
        TextFormatController.subscribeIncreaseFontSize(target: self, action: #selector(didIncreaseFontSize(_:)))
        TextFormatController.subscribeDecreaseFontSize(target: self, action: #selector(didDecreaseFontSize(_:)))
        
        reloadContent()
    }
    
    
    override func didChangeText() {
        super.didChangeText()
        guard DisplayController.notesMode == .text else { return }
        
        let notes = self.attributedString().copy() as! NSAttributedString
        _ = DocumentController.notesDocument?.set(notes: notes, on: PageController.currentPage)
    }
    
    
    @objc func reloadContent() {
        undoManager?.removeAllActions()
        isSelectable = DisplayController.notesMode == .text
        isEditable = isSelectable
        let previousColor = textColor
        textStorage?.setAttributedString(DocumentController.currentNotes)
        textColor = previousColor
        if DisplayController.notesMode == .embedded {
            font = NSFont.systemFont(ofSize: embeddedFontSize)
            scrollToBeginningOfDocument(nil)
        }
    }


    @objc private func documentDidChange(_ notification: Notification) {
        // A rebuild can change notes without changing the page. Leave RTF editing alone.
        if notification.isDocumentReload && DisplayController.notesMode == .embedded {
            reloadContent()
        }
    }
    
    
    
    
    // MARK: - Modify
    
    func increaseFontSize() {
        guard let currentFontSize = self.font?.pointSize else { return }
        setFontSize(currentFontSize + 1.0)
    }
    
    
    func decreaseFontSize() {
        guard let currentFontSize = self.font?.pointSize else { return }
        setFontSize(currentFontSize - 1.0)
    }
    
    
    func setFontSize(_ fontSize: CGFloat) {
        switch DisplayController.notesMode {
        case .embedded:
            embeddedFontSize = fontSize
        case .text:
            DocumentController.notesDocument?.setFontSize(to: fontSize)
        case .split:
            return
        }
        self.font = NSFont.systemFont(ofSize: fontSize)
    }
    
    
    
    
    // MARK: - Controllers
    
    @objc func didIncreaseFontSize(_ notification: Notification) {
        increaseFontSize()
    }
    
    
    @objc func didDecreaseFontSize(_ notification: Notification) {
        decreaseFontSize()
    }
    
    
    
    
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 36 && event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command {
            self.window?.makeFirstResponder(nil)
        } else {
            super.keyDown(with: event)
        }
    }
    

    override func becomeFirstResponder() -> Bool {
        let shouldBecomeFirstResponder = super.becomeFirstResponder()
        if shouldBecomeFirstResponder {
            responderDelegate?.didBecomeFirstResponder()
        }
        return shouldBecomeFirstResponder
    }


    override func resignFirstResponder() -> Bool {
        let shouldResignFirstResponder = super.resignFirstResponder()
        if shouldResignFirstResponder {
            responderDelegate?.didResignFirstResponder()
        }
        return shouldResignFirstResponder
    }
}




protocol TextViewResponderDelegate {
    func didBecomeFirstResponder()
    func didResignFirstResponder()
}
