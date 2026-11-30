// MBC5-compatible mapper for "Gameboy Cart MBC5 Compatible CPLD 2MB ROM 32KB SRAM"
// Target: Altera EPM3032ATC44 (pinout in gb_mbc5.qsf)
//
// ROM : 29F016, 2MB = 128 x 16KB banks (flash /CE = A15, /OE = RD, /WE = WR direct)
// RAM : 62C256, 32KB = 4 x 8KB banks  (/CE = RAM_CS via TPS3613 CE gating)
//
// Reliability measures:
//  * All registers async-reset by cart /RST (also driven low by TPS3613 at ~4.15V),
//    so RAM is disabled on power-up, power-down and console reset.
//  * RAM_CS is additionally gated combinationally by /RST.
//  * RAM_CS decoded from the console's /CS (which is only asserted once the address
//    is stable) plus A15/A14/A13 - never from A-lines alone.
//  * RAM enable requires exactly $0A on D6..D0 (D7 not routed to CPLD).
//  * Registers latch on the rising edge of /WR, when address and data are stable.
//  * SRAM A13 (AA13) comes straight from a register, never from the address bus.
module gb_mbc5 (
    input  wire       wr_n,     // pin 2
    input  wire       rd_n,     // pin 3  (unused, kept for pin reservation)
    input  wire       cs_n,     // pin 5  cart /CS (MREQ)
    input  wire       rst_n,    // pin 44 cart /RST
    input  wire       a12,      // pin 6
    input  wire       a13,      // pin 8
    input  wire       a14,      // pin 10
    input  wire       a15,      // pin 12
    input  wire [6:0] d,        // D0..D6

    output wire       aa13,     // SRAM A13
    output wire       rra14,    // flash A14 AND SRAM A14 (shared net)
    output wire       rra15,    // flash A15
    output wire       rra16,    // flash A16
    output wire       ra17,     // flash A17
    output wire       ra18,     // flash A18
    output wire       ra19,     // flash A19
    output wire       ra20,     // flash A20
    output wire       ram_cs_n  // to TPS3613 /CEIN
);

    reg [6:0] rom_bank;   // 7 bits = 128 banks = 2MB
    reg [1:0] ram_bank;   // 2 bits = 4 banks = 32KB
    reg       ram_en;

    // Register writes: 0000-7FFF, latched at end of write cycle.
    always @(posedge wr_n or negedge rst_n) begin
        if (!rst_n) begin
            rom_bank <= 7'd1;
            ram_bank <= 2'd0;
            ram_en   <= 1'b0;
        end else if (!a15) begin
            case ({a14, a13})
                2'b00: ram_en <= (d == 7'h0A);              // 0000-1FFF
                2'b01: if (!a12) rom_bank <= d;             // 2000-2FFF (3000-3FFF = bit 8, n/a for 2MB)
                2'b10: ram_bank <= d[1:0];                  // 4000-5FFF
                default: ;                                  // 6000-7FFF unused on MBC5
            endcase
        end
    end

    // ROM: 0000-3FFF -> bank 0, 4000-7FFF -> rom_bank (MBC5 allows bank 0 here).
    wire [6:0] rom_hi = a14 ? rom_bank : 7'd0;

    // RRA14 is shared with SRAM A14: give it the RAM bank bit whenever A15=1
    // (flash is deselected then, since flash /CE = A15).
    assign rra14 = a15 ? ram_bank[1] : rom_hi[0];
    assign {ra20, ra19, ra18, ra17, rra16, rra15} = rom_hi[6:1];
    assign aa13  = ram_bank[0];

    // SRAM select: A000-BFFF, enabled, not in reset.
    assign ram_cs_n = ~(ram_en & rst_n & ~cs_n & a15 & ~a14 & a13);

endmodule
