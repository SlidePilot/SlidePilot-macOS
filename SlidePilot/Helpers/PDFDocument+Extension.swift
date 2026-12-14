//
//  PDFDocument+Extension.swift
//  SlidePilot
//
//  Created by Pascal Braband on 24.06.20.
//  Copyright © 2020 Pascal Braband. All rights reserved.
//

import Cocoa
import PDFKit

extension PDFDocument {
    
    /// Read sticky notes in page annotation order, including hidden Beamer notes.
    /// Hide only their icons in the in-memory presentation, not other PDF markup.
    func collectEmbeddedNotes() -> [Int: String] {
        var notes = [Int: String]()
        for index in 0..<pageCount {
            guard let page = page(at: index) else { continue }
            var paragraphs = [String]()
            for annotation in page.annotations where annotation.type == "Text" {
                guard let text = annotation.contents?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !text.isEmpty else { continue }
                paragraphs.append(text)
                if annotation.shouldDisplay {
                    annotation.shouldDisplay = false
                }
            }
            if !paragraphs.isEmpty {
                notes[index] = paragraphs.joined(separator: "\n\n")
            }
        }
        return notes
    }


    func notesPosition() -> DisplayController.NotesPosition? {
        guard let keywords = ((self.documentAttributes as? [String: Any])?["Keywords"] as? [Any]) else { return nil }
        
        for keyword in keywords {
            guard let keywordString = keyword as? String else { continue }
            if keywordString == "SP-Right" {
                return .right
            } else if keywordString == "SP-Left" {
                return .left
            } else if keywordString == "SP-Top" {
                return .top
            } else if keywordString == "SP-Bottom" {
                return .bottom
            }
        }
        
        return nil
    }
}
