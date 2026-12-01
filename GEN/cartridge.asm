; Read a cartridge save cell before writing. A blank cell is programmed once.
        org     0
        dc.l    $fffffc,start
        org     $100
        dc.b    "SEGA MEGA DRIVE "
        org     $1ef
        dc.b    "WU"           ; fixture type and region are set by run.py
        org     $200
start:
        move.w  #$2700,sr
        moveq   #0,d5          ; OR of all unexpected EEPROM NACKs
        move.b  $1ef,d7
        cmpi.b  #'W',d7
        beq.s   wordSram
        cmpi.b  #'O',d7
        beq.s   oddSram

        lea     $200000,a0
        moveq   #0,d6          ; Sega SDA output is bit 0
        cmpi.b  #'A',d7
        bne.s   eeprom
        moveq   #1,d6          ; Acclaim SDA output is bit 1
eeprom:
        bsr.s   readCell
        move.w  d0,$ff0010
        cmpi.w  #$ff,d0
        bne.s   saved
        bsr     eeStart
        bsr     eeWriteAddress
        moveq   #-91,d0        ; $A5
        bsr     eeSend
        bsr     eeStop
        bsr.s   readCell
        bra.s   saved

wordSram:
        move.w  $200000,d0
        move.w  d0,$ff0010
        cmpi.w  #$ffff,d0
        bne.s   saved
        move.w  #$a55a,$200000
        move.w  $200000,d0
        bra.s   saved

oddSram:
        moveq   #0,d0
        move.b  $200001,d0
        move.w  d0,$ff0010
        cmpi.b  #$ff,d0
        bne.s   saved
        move.b  #$a5,$200001
        move.b  $200001,d0

saved:
        move.w  d0,$ff0012
        move.w  d5,$ff0014
        move.l  #$53415645,$ff0000
done:   bra.s   done

; Read cell $23. Sega puts the cell in the first byte. Acclaim uses a
; device select and a separate address byte, then needs a repeated START.
readCell:
        bsr.s   eeStart
        moveq   #$47,d0
        tst.b   d6
        beq.s   readAddress
        bsr.s   eeWriteAddress
        bsr.s   eeStart
        moveq   #-95,d0        ; $A1, Acclaim read
readAddress:
        bsr.s   eeSend
        moveq   #0,d0
        moveq   #7,d1
readBit:
        move.w  #1,(a0)
        move.w  #3,(a0)
        bsr.s   eeReadSda
        add.w   d0,d0
        or.w    d2,d0
        dbra    d1,readBit
        move.w  #1,(a0)        ; release SDA for the final NACK
        move.w  #3,(a0)
        bra.s   eeStop

eeWriteAddress:
        moveq   #$46,d0        ; Sega write to $23
        tst.b   d6
        beq.s   eeSend
        moveq   #-96,d0        ; $A0, Acclaim write
        bsr.s   eeSend
        moveq   #$23,d0

eeSend:
        moveq   #7,d1
sendBit:
        add.b   d0,d0
        scs     d2
        andi.w  #1,d2
        move.w  d2,(a0)
        ori.w   #2,d2
        move.w  d2,(a0)
        dbra    d1,sendBit
        move.w  #1,(a0)
        move.w  #3,(a0)
        bsr.s   eeReadSda
        or.w    d2,d5
        rts

eeReadSda:
        move.w  (a0),d2
        lsr.w   d6,d2
        andi.w  #1,d2
        rts

eeStart:
        move.w  #1,(a0)
        move.w  #3,(a0)
        move.w  #2,(a0)
        rts

eeStop:
        move.w  #0,(a0)
        move.w  #2,(a0)
        move.w  #3,(a0)
        rts
        end
