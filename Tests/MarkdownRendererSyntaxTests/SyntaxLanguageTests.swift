import Foundation
import Testing
@testable import MarkdownRendererSyntax

struct SyntaxLanguageTests {
    // MARK: - Public Properties
    /// Code of every language with the kind of each part, for example `⟨let:keyword⟩ a = ⟨1:number⟩`.
    static let examples: [(language: SyntaxLanguage, code: String)] = [
        (.bash, #"""
        ⟨#!/bin/bash:comment⟩
        ⟨# Installs the app:comment⟩
        ⟨export:keyword⟩ ⟨NAME:property⟩=⟨"World :string⟩⟨$USER:property⟩⟨":string⟩
        ⟨if:keyword⟩ [ -f ~/.zshrc ]; ⟨then:keyword⟩
          ⟨echo:function⟩ ⟨"Hello :string⟩⟨${NAME}:property⟩⟨: :string⟩$(⟨date:function⟩ +%s)⟨":string⟩ | ⟨grep:function⟩ ⟨-i:constant⟩ hello > out.txt
        ⟨fi:keyword⟩
        ⟨npm:function⟩ install ⟨--save-dev:constant⟩ typescript && ⟨git:function⟩ commit ⟨-m:constant⟩ ⟨'done':string⟩
        """#),
        (.c, #"""
        ⟨#include:attribute⟩ ⟨<stdio.h>:string⟩
        ⟨#define:attribute⟩ ⟨MAX_SIZE:constant⟩ 10
        ⟨typedef:keyword⟩ ⟨struct:keyword⟩ { ⟨int:type⟩ ⟨x:property⟩; } ⟨Point:type⟩;
        ⟨static:keyword⟩ ⟨int:type⟩ ⟨add:function⟩(⟨int:type⟩ a, ⟨const:keyword⟩ ⟨char:type⟩ *b) {
            ⟨// Adds:comment⟩
            ⟨printf:function⟩(⟨"Sum: %d:string⟩⟨\n:escape⟩⟨":string⟩, a);
            ⟨return:keyword⟩ p->⟨x:property⟩ + ⟨MAX_SIZE:constant⟩ + ⟨sizeof:keyword⟩(Point);
        }
        """#),
        (.css, #"""
        ⟨@media:keyword⟩ (⟨max-width:property⟩: ⟨600px:number⟩) {
          .⟨card:type⟩:⟨hover:attribute⟩, #⟨main:type⟩ > ⟨a:tag⟩[⟨href:attribute⟩=⟨"x":string⟩] { ⟨color:property⟩: ⟨#ff0000:number⟩; ⟨margin:property⟩: ⟨0:number⟩ auto ⟨!important:keyword⟩; }
        }
        :⟨root:attribute⟩ { ⟨--gap:property⟩: ⟨1.5rem:number⟩; ⟨width:property⟩: ⟨calc:function⟩(⟨100%:number⟩ - ⟨var:function⟩(--gap)); } ⟨/* note */:comment⟩
        """#),
        (.diff, #"""
        ⟨diff --git a/a.txt b/a.txt:keyword⟩
        ⟨index :keyword⟩⟨1234567:constant⟩⟨..:keyword⟩⟨89abcde:constant⟩⟨ 100644:keyword⟩
        ⟨--- a/a.txt:deleted⟩
        ⟨+++ b/a.txt:inserted⟩
        ⟨@@ -1,2 +1,2 @@:attribute⟩
         same
        ⟨-old:deleted⟩
        ⟨+new:inserted⟩
        """#),
        (.go, #"""
        ⟨package:keyword⟩ main
        ⟨import:keyword⟩ ⟨"fmt":string⟩
        ⟨type:keyword⟩ ⟨User:type⟩ ⟨struct:keyword⟩ { ⟨Name:property⟩ ⟨string:type⟩ ⟨`json:"name"`:string⟩ }
        ⟨func:keyword⟩ (u *⟨User:type⟩) ⟨Greet:function⟩(times ⟨int:type⟩) ⟨error:type⟩ {
            ⟨for:keyword⟩ i := ⟨0:number⟩; i < times; i++ { fmt.⟨Printf:function⟩(⟨"Hi %s:string⟩⟨\n:escape⟩⟨":string⟩, u.⟨Name:property⟩) } ⟨// loop:comment⟩
            ⟨return:keyword⟩ ⟨nil:constant⟩
        }
        """#),
        (.html, #"""
        ⟨<!DOCTYPE html>:keyword⟩
        <⟨div:tag⟩ ⟨class:attribute⟩=⟨"box":string⟩ ⟨hidden:attribute⟩>Tom ⟨&amp;:escape⟩ Jerry</⟨div:tag⟩>
        <⟨style:tag⟩>⟨p:tag⟩ { ⟨color:property⟩: red; }</⟨style:tag⟩>
        <⟨script:tag⟩>⟨const:keyword⟩ a = ⟨"x":string⟩; ⟨// hi:comment⟩</⟨script:tag⟩>
        ⟨<!-- end -->:comment⟩
        """#),
        (.java, #"""
        ⟨import:keyword⟩ java.util.List;
        ⟨@Override:attribute⟩
        ⟨public:keyword⟩ ⟨class:keyword⟩ ⟨Main:type⟩ ⟨extends:keyword⟩ ⟨Base:type⟩<⟨String:type⟩> {
            ⟨private:keyword⟩ ⟨static:keyword⟩ ⟨final:keyword⟩ ⟨int:type⟩ ⟨MAX_COUNT:constant⟩ = ⟨5:number⟩;
            ⟨public:keyword⟩ ⟨void:type⟩ ⟨run:function⟩(⟨List:type⟩<⟨String:type⟩> args) ⟨throws:keyword⟩ ⟨IOException:type⟩ {
                ⟨System:type⟩.⟨out:property⟩.⟨println:function⟩(⟨"Hi:string⟩⟨\n:escape⟩⟨":string⟩ + ⟨this:keyword⟩.⟨name:property⟩ + ⟨'c':string⟩); ⟨/* x */:comment⟩
                ⟨var:type⟩ x = ⟨new:keyword⟩ ⟨Foo:type⟩(⟨null:constant⟩, ⟨true:constant⟩, ⟨1.5f:number⟩);
            }
        }
        """#),
        (.javaScript, #"""
        ⟨import:keyword⟩ ⟨React:type⟩, { useState } ⟨from:keyword⟩ ⟨"react":string⟩;
        ⟨const:keyword⟩ ⟨greet:function⟩ = ⟨async:keyword⟩ (name) => { ⟨await:keyword⟩ ⟨sleep:function⟩(⟨100:number⟩); ⟨return:keyword⟩ ⟨`Hi :string⟩⟨${:escape⟩name.⟨toUpperCase:function⟩()⟨}:escape⟩⟨!:string⟩⟨\n:escape⟩⟨`:string⟩; };
        ⟨class:keyword⟩ ⟨Counter:type⟩ ⟨extends:keyword⟩ ⟨Base:type⟩ { ⟨#count:property⟩ = ⟨0:number⟩; ⟨increment:function⟩() { ⟨this:keyword⟩.⟨#count:property⟩ += ⟨1:number⟩; } }
        ⟨const:keyword⟩ view = <⟨Button:type⟩ ⟨onClick:attribute⟩={() => ⟨greet:function⟩(⟨"a":string⟩)} ⟨disabled:attribute⟩><⟨p:tag⟩ ⟨className:attribute⟩=⟨"x":string⟩>Text ⟨&amp;:escape⟩</⟨p:tag⟩></⟨Button:type⟩>;
        ⟨if:keyword⟩ (x === ⟨null:constant⟩ && ⟨/ab+c/:string⟩.⟨test:function⟩(y)) console.⟨log:function⟩(⟨MAX_COUNT:constant⟩, ⟨undefined:constant⟩); ⟨// done:comment⟩
        """#),
        (.json, #"""
        { ⟨"name":property⟩: ⟨"A:string⟩⟨\n:escape⟩⟨":string⟩, ⟨"count":property⟩: ⟨-1.5e3:number⟩, ⟨"list":property⟩: [⟨true:constant⟩, ⟨null:constant⟩], ⟨"nested":property⟩: { ⟨"a":property⟩: ⟨false:constant⟩ } }
        """#),
        (.python, #"""
        ⟨from:keyword⟩ dataclasses ⟨import:keyword⟩ dataclass
        ⟨@dataclass:attribute⟩(⟨frozen:property⟩=⟨True:constant⟩)
        ⟨class:keyword⟩ ⟨Point:type⟩(⟨Base:type⟩):
            ⟨"""A point.""":string⟩
            x: ⟨int:type⟩ = ⟨0:number⟩
            ⟨def:keyword⟩ ⟨move:function⟩(⟨self:keyword⟩, dx: ⟨list:type⟩[⟨str:type⟩]) -> ⟨Optional:type⟩[⟨Point:type⟩]:
                ⟨print:function⟩(⟨f"x = :string⟩{⟨self:keyword⟩.⟨x:property⟩ + ⟨1:number⟩!r}⟨\n:escape⟩⟨":string⟩, ⟨end:property⟩=⟨"":string⟩)  ⟨# comment:comment⟩
                ⟨return:keyword⟩ ⟨None:constant⟩ ⟨if:keyword⟩ ⟨not:keyword⟩ dx ⟨else:keyword⟩ ⟨Point:type⟩(⟨x:property⟩=⟨MAX_X:constant⟩)
        """#),
        (.ruby, #"""
        ⟨require:keyword⟩ ⟨"json":string⟩
        ⟨class:keyword⟩ ⟨User:type⟩ < ⟨Base:type⟩
          ⟨attr_reader:keyword⟩ ⟨:name:constant⟩
          ⟨def:keyword⟩ ⟨initialize:function⟩(name, ⟨age:property⟩: ⟨3:number⟩) = ⟨@name:property⟩ = name
          ⟨def:keyword⟩ ⟨greet:function⟩
            ⟨puts:function⟩ ⟨"Hi :string⟩⟨#{:escape⟩⟨@name:property⟩.⟨upcase:function⟩⟨}\n:escape⟩⟨":string⟩ ⟨if:keyword⟩ name != ⟨nil:constant⟩ ⟨# x:comment⟩
            [⟨1:number⟩, ⟨2:number⟩].⟨map:function⟩ { |x| x * ⟨MAX:constant⟩ }
          ⟨end:keyword⟩
        ⟨end:keyword⟩
        """#),
        (.rust, #"""
        ⟨use:keyword⟩ std::collections::⟨HashMap:type⟩;
        ⟨#[derive(:attribute⟩⟨Debug:type⟩⟨)]:attribute⟩
        ⟨pub:keyword⟩ ⟨struct:keyword⟩ ⟨Point:type⟩<⟨'a:attribute⟩> { ⟨x:property⟩: &⟨'a:attribute⟩ ⟨str:type⟩ }
        ⟨impl:keyword⟩ ⟨Point:type⟩<⟨'_:attribute⟩> {
            ⟨pub:keyword⟩ ⟨fn:keyword⟩ ⟨new:function⟩(x: ⟨i32:type⟩) -> ⟨Option:type⟩<⟨Self:type⟩> {
                ⟨let:keyword⟩ ⟨mut:keyword⟩ map = ⟨HashMap:type⟩::⟨new:function⟩(); ⟨// map:comment⟩
                ⟨println!:function⟩(⟨"x = {}:string⟩⟨\n:escape⟩⟨":string⟩, ⟨self:keyword⟩.x);
                ⟨match:keyword⟩ x { ⟨1:number⟩ => ⟨Some:type⟩(⟨true:constant⟩), _ => ⟨None:type⟩ }
            }
        }
        """#),
        (.swift, #"""
        ⟨import:keyword⟩ SwiftUI
        ⟨@MainActor:attribute⟩
        ⟨struct:keyword⟩ ⟨ContentView:type⟩: ⟨View:type⟩ {
            ⟨@State:attribute⟩ ⟨private:keyword⟩ ⟨var:keyword⟩ count = ⟨0:number⟩
            ⟨/// Text:comment⟩
            ⟨var:keyword⟩ body: ⟨some:keyword⟩ ⟨View:type⟩ {
                ⟨Text:type⟩(⟨"Count: :string⟩⟨\(:escape⟩count + ⟨1:number⟩⟨)\n:escape⟩⟨":string⟩).⟨font:function⟩(.⟨title:property⟩).⟨padding:function⟩(⟨1.5:number⟩)
                ⟨guard:keyword⟩ ⟨let:keyword⟩ x = items.⟨first:function⟩(where: { $0 == ⟨nil:constant⟩ }) ⟨else:keyword⟩ { ⟨return:keyword⟩ }
            }
            ⟨func:keyword⟩ ⟨load:function⟩<⟨T:type⟩: ⟨Sendable:type⟩>(_ id: ⟨T:type⟩) ⟨async:keyword⟩ ⟨throws:keyword⟩ -> [⟨String:type⟩]? { ⟨try:keyword⟩ ⟨await:keyword⟩ ⟨fetch:function⟩(id, isOn: ⟨true:constant⟩) }
        }
        ⟨#if DEBUG:attribute⟩
        ⟨#Preview:attribute⟩ { ⟨ContentView:type⟩() }
        ⟨#endif:attribute⟩
        """#),
        (.toml, #"""
        ⟨title:property⟩ = ⟨"A:string⟩⟨\n:escape⟩⟨":string⟩
        [⟨owner:type⟩.⟨info:type⟩]
        ⟨born:property⟩ = ⟨1979-05-27T07:32:00Z:number⟩ ⟨# date:comment⟩
        ⟨"a b":property⟩ = [⟨1:number⟩, ⟨2.5:number⟩, ⟨true:constant⟩]
        [[⟨items:type⟩]]
        ⟨a:property⟩.⟨b:property⟩ = ⟨1:number⟩
        """#),
        (.tsx, #"""
        ⟨type:keyword⟩ ⟨Props:type⟩ = { ⟨title:property⟩: ⟨string:type⟩; ⟨onTap:property⟩?: () => ⟨void:type⟩ };
        ⟨export:keyword⟩ ⟨const:keyword⟩ ⟨Card:function⟩: ⟨React:type⟩.⟨FC:type⟩<⟨Props:type⟩> = ({ title }) => <⟨div:tag⟩ ⟨className:attribute⟩=⟨"card":string⟩>{title}</⟨div:tag⟩>;
        """#),
        (.typeScript, #"""
        ⟨interface:keyword⟩ ⟨User:type⟩<⟨T:type⟩> ⟨extends:keyword⟩ ⟨Base:type⟩ { ⟨readonly:keyword⟩ ⟨id:property⟩: ⟨number:type⟩; ⟨name:property⟩?: ⟨string:type⟩; ⟨load:function⟩(): ⟨Promise:type⟩<⟨void:type⟩> }
        ⟨enum:keyword⟩ ⟨Color:type⟩ { ⟨Red:property⟩ = ⟨"RED":string⟩ }
        ⟨export:keyword⟩ ⟨function:keyword⟩ ⟨first:function⟩<⟨T:type⟩>(items: ⟨T:type⟩[], n: ⟨number:type⟩ = ⟨1:number⟩): ⟨T:type⟩ | ⟨undefined:constant⟩ { ⟨return:keyword⟩ items[⟨0:number⟩] ⟨as:keyword⟩ ⟨T:type⟩; }
        ⟨@Component:attribute⟩({ ⟨selector:property⟩: ⟨"app":string⟩ }) ⟨class:keyword⟩ ⟨App:type⟩ { ⟨private:keyword⟩ ⟨x:property⟩!: ⟨number:type⟩; }
        """#),
        (.yaml, #"""
        ⟨# config:comment⟩
        ⟨name:property⟩: ⟨CI:string⟩
        ⟨on:property⟩: [⟨push:string⟩]
        ⟨jobs:property⟩:
          ⟨build:property⟩: ⟨&default:attribute⟩
            ⟨steps:property⟩:
              - ⟨run:property⟩: ⟨"echo :string⟩⟨\n:escape⟩⟨":string⟩
                ⟨count:property⟩: ⟨3:number⟩
                ⟨ok:property⟩: ⟨true:constant⟩
            ⟨script:property⟩: ⟨|
              npm install:string⟩
        """#),
    ]

    // MARK: - Methods
    @Test("The parts of the code are recognized", arguments: examples)
    func recognizesParts(_ language: SyntaxLanguage, _ expected: String) throws {
        #expect(try marked(unmarked(expected), as: language) == expected)
    }

    @Test("There is an example for every language")
    func everyLanguageHasAnExample() {
        #expect(Set(Self.examples.map(\.language)) == Set(SyntaxLanguage.allCases))
    }
}
