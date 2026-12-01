; Run after the Z80 has been released. All display I/O follows the measurement.
AudioPlane      equ     $c000
AudioRowBytes   equ     64*2
AudioLeft       equ     4*2
AudioBarTiles   equ     30
AudioFontTile   equ     2
AudioAsciiTile  equ     AudioFontTile-$20
AudioDigitTile  equ     AudioFontTile+'0'-$20
AudioCyan       equ     $2000
AudioAmber      equ     $4000

audioWait:
        cmpi.b  #$49,$a01f13   ; Last byte of the Z80's AUDI completion marker.
        bne.s   audioWait
        move.w  #$0100,$a11100
audioBus:
        btst    #0,$a11100
        bne.s   audioBus
        moveq   #0,d6
        move.b  $a01f09,d6
        lsl.w   #8,d6
        move.b  $a01f08,d6    ; RAM count
        moveq   #0,d7
        move.b  $a01f0b,d7
        lsl.w   #8,d7
        move.b  $a01f0a,d7    ; ROM count
        move.w  #0,$a11100

        lea     $c00000,a4
        lea     $c00004,a5
        lea     audioVdpRegisters(pc),a0
        moveq   #(audioVdpEnd-audioVdpRegisters)/2-1,d0
audioVdpInit:
        move.w  (a0)+,(a5)
        dbra    d0,audioVdpInit

        move.l  #$40000000,(a5)
        moveq   #0,d0
        move.w  #$7fff,d1     ; Clear VRAM, including both tile maps and scroll tables.
audioClearVram:
        move.w  d0,(a4)
        dbra    d1,audioClearVram

        move.l  #$c0000000,(a5)
        move.w  #$0200,(a4)   ; Navy backdrop, white text.
        move.w  #$0eee,(a4)
        move.l  #$c0220000,(a5)
        move.w  #$0ee0,(a4)   ; Cyan
        move.l  #$c0420000,(a5)
        move.w  #$00ae,(a4)   ; Amber

        move.l  #$40200000,(a5)
        moveq   #7,d0        ; Tile 1 is a solid bar segment.
audioSolidTile:
        move.l  #$11111111,(a4)
        dbra    d0,audioSolidTile
        bsr     audioLoadFont

        move.w  #AudioPlane+3*AudioRowBytes+AudioLeft,d0
        bsr     audioSetMapAddress
        lea     audioTitle(pc),a0
        moveq   #0,d2
        bsr     audioDrawText

        move.w  #AudioPlane+8*AudioRowBytes+AudioLeft,d0
        bsr     audioSetMapAddress
        lea     audioRam(pc),a0
        bsr     audioDrawText
        move.w  d6,d0
        bsr     audioDrawCount
        move.w  #AudioPlane+10*AudioRowBytes+AudioLeft,d0
        bsr     audioSetMapAddress
        moveq   #AudioBarTiles,d0
        move.w  #AudioCyan+1,d1
        bsr     audioDrawBar

        move.w  #AudioPlane+14*AudioRowBytes+AudioLeft,d0
        bsr     audioSetMapAddress
        lea     audioRom(pc),a0
        bsr     audioDrawText
        move.w  d7,d0
        bsr     audioDrawCount
        move.w  #AudioPlane+16*AudioRowBytes+AudioLeft,d0
        bsr     audioSetMapAddress
        moveq   #AudioBarTiles,d0
        tst.w   d6
        beq.s   audioRomBar
        cmp.w   d6,d7
        bhs.s   audioRomBar
        move.w  d7,d0
        mulu.w  #AudioBarTiles,d0
        divu.w  d6,d0
audioRomBar:
        move.w  #AudioAmber+1,d1
        bsr     audioDrawBar

        move.w  #AudioPlane+21*AudioRowBytes+AudioLeft,d0
        bsr     audioSetMapAddress
        move.w  d7,d0
        mulu.w  #100,d0
        move.w  d6,d1
        mulu.w  #98,d1
        lea     audioNoWait(pc),a0
        move.w  #AudioAmber,d2
        tst.w   d7
        beq.s   audioVerdict
        cmp.l   d1,d0
        bhs.s   audioVerdict
        lea     audioWaitFound(pc),a0
        move.w  #AudioCyan,d2
audioVerdict:
        bsr     audioDrawText
        move.w  #$8144,(a5)
audioIdle:
        bra.s   audioIdle

; Set a tile-map address in plane A. All displayed rows fit in its $C000 page.
audioSetMapAddress:
        andi.l  #$3fff,d0
        swap    d0
        ori.l   #$40000003,d0
        move.l  d0,(a5)
        rts

audioDrawText:
        moveq   #0,d1
        move.b  (a0)+,d1
        beq.s   audioTextEnd
        addi.w  #AudioAsciiTile,d1
        or.w    d2,d1
        move.w  d1,(a4)
        bra.s   audioDrawText
audioTextEnd:
        rts

audioDrawCount:
        ; The timer loop fits in three digits. Saturate unexpected larger counts.
        cmpi.w  #999,d0
        bls.s   audioCountFits
        move.w  #999,d0
audioCountFits:
        andi.l  #$ffff,d0
        divu.w  #100,d0
        move.w  d0,d1
        addi.w  #AudioDigitTile,d1
        move.w  d1,(a4)
        clr.w   d0
        swap    d0
        divu.w  #10,d0
        move.w  d0,d1
        addi.w  #AudioDigitTile,d1
        move.w  d1,(a4)
        swap    d0
        addi.w  #AudioDigitTile,d0
        move.w  d0,(a4)
        rts

audioDrawBar:
        subq.w  #1,d0
        bmi.s   audioBarEnd
audioBarTile:
        move.w  d1,(a4)
        dbra    d0,audioBarTile
audioBarEnd:
        rts

; Expand each 1-bit glyph row to packed Genesis 4-bit pixels.
audioLoadFont:
        lea     audioFont(pc),a0
        move.w  #audioFontEnd-audioFont-1,d3
audioGlyphRow:
        move.b  (a0)+,d0
        moveq   #0,d1
        moveq   #7,d2
audioGlyphPixel:
        lsl.l   #4,d1
        add.b   d0,d0
        bcc.s   audioGlyphBlank
        addq.l  #1,d1
audioGlyphBlank:
        dbra    d2,audioGlyphPixel
        move.l  d1,(a4)
        dbra    d3,audioGlyphRow
        rts

audioVdpRegisters:
        dc.w    $8004,$8104,$8230,$8334,$8407,$8578,$8700
        dc.w    $8aff,$8b00,$8c81,$8d3f,$8f02,$9001,$9100,$9200
audioVdpEnd:

audioTitle:     dc.b    "Z80 BUS WAIT",0
audioRam:       dc.b    "RAM  ",0
audioRom:       dc.b    "ROM  ",0
audioWaitFound: dc.b    "WAIT DETECTED",0
audioNoWait:    dc.b    "NO WAIT DETECTED",0

; One eight-byte tile per ASCII character from $20 to $5A.
audioFont:
        dcb.b   16*8,0       ; Space through slash.
        dc.b    $38,$44,$4c,$54,$64,$44,$38,0 ; 0
        dc.b    $10,$30,$10,$10,$10,$10,$38,0 ; 1
        dc.b    $38,$44,$04,$08,$10,$20,$7c,0 ; 2
        dc.b    $78,$04,$04,$38,$04,$04,$78,0 ; 3
        dc.b    $08,$18,$28,$48,$7c,$08,$08,0 ; 4
        dc.b    $7c,$40,$40,$78,$04,$04,$78,0 ; 5
        dc.b    $38,$40,$40,$78,$44,$44,$38,0 ; 6
        dc.b    $7c,$04,$08,$10,$20,$20,$20,0 ; 7
        dc.b    $38,$44,$44,$38,$44,$44,$38,0 ; 8
        dc.b    $38,$44,$44,$3c,$04,$04,$38,0 ; 9
        dcb.b   7*8,0        ; Colon through at sign.
        dc.b    $38,$44,$44,$7c,$44,$44,$44,0 ; A
        dc.b    $78,$44,$44,$78,$44,$44,$78,0 ; B
        dc.b    $38,$44,$40,$40,$40,$44,$38,0 ; C
        dc.b    $78,$44,$44,$44,$44,$44,$78,0 ; D
        dc.b    $7c,$40,$40,$78,$40,$40,$7c,0 ; E
        dcb.b   3*8,0        ; F through H.
        dc.b    $38,$10,$10,$10,$10,$10,$38,0 ; I
        dcb.b   3*8,0        ; J through L.
        dc.b    $44,$6c,$54,$54,$44,$44,$44,0 ; M
        dc.b    $44,$64,$54,$4c,$44,$44,$44,0 ; N
        dc.b    $38,$44,$44,$44,$44,$44,$38,0 ; O
        dcb.b   2*8,0        ; P and Q.
        dc.b    $78,$44,$44,$78,$50,$48,$44,0 ; R
        dc.b    $3c,$40,$40,$38,$04,$04,$78,0 ; S
        dc.b    $7c,$10,$10,$10,$10,$10,$10,0 ; T
        dc.b    $44,$44,$44,$44,$44,$44,$38,0 ; U
        dcb.b   8,0          ; V
        dc.b    $44,$44,$44,$54,$54,$6c,$44,0 ; W
        dcb.b   2*8,0        ; X and Y.
        dc.b    $7c,$04,$08,$10,$20,$40,$7c,0 ; Z
audioFontEnd:
        even
