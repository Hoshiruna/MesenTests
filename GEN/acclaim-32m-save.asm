; SPDX-License-Identifier: GPL-3.0-or-later
; Assemble with ASM68K /p "acclaim-32m-save.asm,acclaim-32m-save.gen"

SclPort         equ     $200800
SdaPort         equ     SclPort+1
LastWindowWord  equ     $2ffffe
AboveWindow     equ     SclPort+$100000
RomWord         equ     $4d42
LastRomWord     equ     $5a3c
DeviceBank0     equ     $a0
DeviceBank1     equ     $a2
SaveAddress     equ     $22
ValueBank0      equ     $a6
ValueBank1      equ     $69
PlaneA          equ     $c000
RowBytes        equ     64*2
Left            equ     4

        org     0
        dc.l    $ffff00,Start
        dcb.l   62,Halt
        dc.b    "SEGA MEGA DRIVE "
        dcb.b   $120-*,32
        dc.b    "ACCLAIM 32M SAVE TEST"
        dcb.b   $150-*,32
        dc.b    "ACCLAIM 32M SAVE TEST"
        dcb.b   $180-*,32
        dc.b    "GM T-81406 -01" ; Select the 32M board with a 24C04.
        dc.w    0
        dc.b    "J               "
        dc.l    0,RomEnd-1,$ff0000,$ffffff
        dcb.b   $1f0-*,32
        dc.b    "JUE             "

Start:
        move.w  #$2700,sr
        move.b  $a10001,d0
        andi.b  #$0f,d0
        beq.s   Init
        move.l  #'SEGA',$a14000
Init:
        lea     SclPort,a1
        lea     SdaPort,a2
        lea     $c00000,a4
        lea     4(a4),a5
        bsr     InitVdp

        lea     BootError(pc),a3
        cmpi.w  #RomWord,(a1)
        bne     ShowError
        cmpi.w  #LastRomWord,LastWindowWord
        bne     ShowError

        lea     SelectError(pc),a3
        move.w  #0,LastWindowWord
        btst    #0,(a2)
        beq     ShowError

        lea     RangeError(pc),a3
        cmpi.w  #RomWord,AboveWindow
        bne     ShowError
        move.w  #1,AboveWindow
        btst    #0,(a2)
        beq     ShowError

        lea     AckError(pc),a3
        moveq   #0,d6
        move.b  #DeviceBank0,d4
        bsr     ReadBank
        cmpi.b  #ValueBank0,d2
        bne.s   ProgramBanks
        move.b  #DeviceBank1,d4
        bsr     ReadBank
        cmpi.b  #ValueBank1,d2
        bne.s   ProgramBanks
        moveq   #1,d6
        bra.s   RestoreRom

ProgramBanks:
        move.b  #DeviceBank0,d4
        move.b  #ValueBank0,d5
        bsr.s   WriteBank
        move.b  #DeviceBank1,d4
        move.b  #ValueBank1,d5
        bsr.s   WriteBank

        move.b  #DeviceBank0,d4
        bsr     ReadBank
        cmpi.b  #ValueBank0,d2
        bne     ReadbackError
        move.b  #DeviceBank1,d4
        bsr     ReadBank
        cmpi.b  #ValueBank1,d2
        bne     ReadbackError

RestoreRom:
        lea     RestoreError(pc),a3
        move.w  #1,(a1)
        cmpi.w  #RomWord,(a1)
        bne     ShowError
        cmpi.w  #LastRomWord,LastWindowWord
        bne     ShowError
        bra     ShowResults

WriteBank:
        bsr.s   SetAddress
        move.b  d5,d0
        move.w  #1,(a1)       ; Clock the data byte while ROM is selected.
        cmpi.w  #RomWord,(a1)
        bne     RestoreFailed
        bsr.s   SendBits
        move.w  #0,(a1)
        bsr.s   ReadAck
        bsr     SerialStop
        move.w  #8191,d0     ; Allow at least 10 ms for the chip to write.
WaitWrite:
        dbra    d0,WaitWrite
        rts

ReadBank:
        bsr.s   SetAddress
        bsr     SerialStart
        move.b  d4,d0
        ori.b   #1,d0
        bsr.s   SendByte

        moveq   #0,d2
        moveq   #7,d3
ReadBit:
        move.b  #1,(a1)
        move.b  (a2),d1
        move.b  #0,(a1)
        add.b   d2,d2
        andi.b  #1,d1
        or.b    d1,d2
        dbra    d3,ReadBit
        move.b  #1,(a1)      ; SDA stays high to NACK the final byte.
        move.b  #0,(a1)
        bra.s   SerialStop

SetAddress:
        bsr.s   SerialStart
        move.b  d4,d0
        bsr.s   SendByte
        moveq   #SaveAddress,d0
SendByte:
        bsr.s   SendBits
ReadAck:
        move.b  #1,(a2)
        move.b  #1,(a1)
        move.b  (a2),d1
        move.b  #0,(a1)
        btst    #0,d1
        bne     ShowError
        rts

SendBits:
        moveq   #7,d3
WriteBit:
        add.b   d0,d0
        scs     d1
        move.b  d1,(a2)
        move.b  #1,(a1)
        move.b  #0,(a1)
        dbra    d3,WriteBit
        rts

SerialStart:
        move.b  #1,(a2)
        move.b  #1,(a1)
        move.b  #0,(a2)
        move.b  #0,(a1)
        rts

SerialStop:
        move.b  #0,(a2)
        move.b  #1,(a1)
        move.b  #1,(a2)
        rts

ReadbackError:
        lea     BankError(pc),a3
        bra.s   ShowError
RestoreFailed:
        lea     RestoreError(pc),a3
ShowError:
        bsr     LoadFont
        move.l  #$c0020000,(a5)
        move.w  #$026e,(a4)
        move.w  #PlaneA+12*RowBytes+Left,d0
        bsr     SetMapAddress
        movea.l a3,a0
        bsr     DrawText
        bra.s   Display

ShowResults:
        bsr     LoadFont
        lea     TextRows(pc),a2
        moveq   #(TextRowsEnd-TextRows)/6-1,d7
DrawLabels:
        move.w  (a2)+,d0
        movea.l (a2)+,a0
        bsr     SetMapAddress
        bsr     DrawText
        dbra    d7,DrawLabels

        move.w  #PlaneA+18*RowBytes+Left,d0
        bsr     SetMapAddress
        lea     WrittenText(pc),a0
        tst.b   d6
        beq.s   DrawStatus
        lea     LoadedText(pc),a0
DrawStatus:
        bsr     DrawText
Display:
        move.w  #$8144,(a5)
Halt:
        bra.s   Halt

InitVdp:
        lea     Registers(pc),a0
        moveq   #(RegistersEnd-Registers)/2-1,d0
SetRegister:
        move.w  (a0)+,(a5)
        dbra    d0,SetRegister
        move.l  #$40000000,(a5)
        move.w  #$7fff,d0
        moveq   #0,d1
ClearVram:
        move.w  d1,(a4)
        dbra    d0,ClearVram
        move.l  #$40000010,(a5)
        move.l  d1,(a4)
        move.l  #$c0000000,(a5)
        move.l  #$020002e4,(a4)
        rts

        include "vdp-text.asm"

Registers:
        dc.w    $8004,$8104,$8230,$833c,$8407,$857c,$8600,$8700
        dc.w    $8800,$8900,$8aff,$8b00,$8c00,$8d3e,$8e00,$8f02
        dc.w    $9001,$9100,$9200
RegistersEnd:

TextRows:
        dc.w    PlaneA+3*RowBytes+Left
        dc.l    Title
        dc.w    PlaneA+7*RowBytes+Left
        dc.l    RomText
        dc.w    PlaneA+9*RowBytes+Left
        dc.l    SerialText
        dc.w    PlaneA+11*RowBytes+Left
        dc.l    RangeText
        dc.w    PlaneA+14*RowBytes+Left
        dc.l    BankText
TextRowsEnd:

Title:          dc.b    "ACCLAIM 32M SAVE",0
RomText:        dc.b    "ROM AT BOOT AND AFTER OK",0
SerialText:     dc.b    "SERIAL SELECT OK",0
RangeText:      dc.b    "ROM ABOVE 2FFFFF OK",0
BankText:       dc.b    "BANK 0 A6   BANK 1 69",0
WrittenText:    dc.b    "WRITTEN  CLOSE AND RELOAD",0
LoadedText:     dc.b    "FOUND ON LOAD",0
BootError:      dc.b    "BOOT ROM ERROR",0
SelectError:    dc.b    "SERIAL SELECT ERROR",0
RangeError:     dc.b    "ROM ABOVE 2FFFFF ERROR",0
AckError:       dc.b    "SERIAL ACK ERROR",0
BankError:      dc.b    "BANK READBACK ERROR",0
RestoreError:   dc.b    "ROM RESTORE ERROR",0
        even
        include "vdp-font.asm"

; Match the core's ROM mirroring with markers at $200800 and $2ffffe.
        dcb.b   $800-*,0
        dc.w    RomWord
        dcb.b   $ffe-*,0
        dc.w    LastRomWord
RomEnd:
        end
