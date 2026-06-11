`timescale 1ns/1ps

module ccm_engine
(
    input  wire        clk,
    input  wire        rst_n,

    //--------------------------------------------------
    // FIFO Interface
    //--------------------------------------------------
    input  wire        fifo_empty,
    output reg         fifo_rd_en,
    input  wire [35:0] fifo_dout,

    //--------------------------------------------------
    // Coefficient Interface
    //--------------------------------------------------
    input  wire        coeff_wr,
    input  wire [3:0]  coeff_addr,
    input  wire signed [15:0] coeff_data,

    //--------------------------------------------------
    // Output Pixel
    //--------------------------------------------------
    output reg         o_valid,
    output reg [11:0]  o_r,
    output reg [11:0]  o_g,
    output reg [11:0]  o_b
);


//====================================================
// Coefficient Memory
//====================================================

reg signed [15:0] coeff_mem [0:8];

integer i;

always @(posedge clk or negedge rst_n)
begin
    if(!rst_n)
    begin
        for(i=0;i<9;i=i+1)
            coeff_mem[i] <= 16'sd0;
    end
    else if(coeff_wr)
    begin
        coeff_mem[coeff_addr] <= coeff_data;
    end
end


//====================================================
// State Machine
//====================================================

localparam IDLE  = 2'd0;
localparam FILL  = 2'd1;
localparam RUN   = 2'd2;
localparam FLUSH = 2'd3;
reg [1:0] state;


//====================================================
// Pixel Registers
//====================================================

reg [11:0] r_reg;
reg [11:0] g_reg;
reg [11:0] b_reg;

reg [11:0] next_r_reg;
reg [11:0] next_g_reg;
reg [11:0] next_b_reg;
//====================================================
// Partial Products
//====================================================

reg signed [31:0] r_p0;
reg signed [31:0] r_p1;
reg signed [31:0] r_p2;
reg signed [31:0] next_r_p0;
reg signed [31:0] next_r_p1;
reg signed [31:0] next_r_p2;
reg signed [31:0] g_p0;
reg signed [31:0] g_p1;
reg signed [31:0] g_p2;

reg signed [31:0] b_p0;
reg signed [31:0] b_p1;
reg signed [31:0] b_p2;
reg signed [31:0] next_g_p0;
reg signed [31:0] next_g_p1;
reg signed [31:0] next_g_p2;

reg signed [31:0] next_b_p0;
reg signed [31:0] next_b_p1;
reg signed [31:0] next_b_p2;

reg signed [35:0] next_r_acc;
reg signed [35:0] next_g_acc;

//====================================================
// Accumulators
//====================================================

reg signed [35:0] r_acc;
reg signed [35:0] g_acc;
reg signed [35:0] b_acc;

reg next_valid;
//====================================================
// Saturation Function
//====================================================

function [11:0] sat12;
input signed [35:0] value;

begin
    if(value < 0)
        sat12 = 12'd0;
    else if(value > 36'sd4095)
        sat12 = 12'hFFF;
    else
        sat12 = value[11:0];
end
endfunction


//====================================================
// Main FSM
//====================================================

always @(posedge clk or negedge rst_n)
begin
    if(!rst_n)
    begin
        state      <= IDLE;

        fifo_rd_en <= 1'b0;

        r_reg      <= 16'd0;
        g_reg      <= 16'd0;
        b_reg      <= 16'd0;

        r_acc      <= 36'd0;
        g_acc      <= 36'd0;
        b_acc      <= 36'd0;

        o_valid    <= 1'b0;
        o_r        <= 12'd0;
        o_g        <= 12'd0;
        o_b        <= 12'd0;
        r_reg <= 12'd0;
        g_reg <= 12'd0;
        b_reg <= 12'd0;

        next_r_reg <= 12'd0;
        next_g_reg <= 12'd0;
        next_b_reg <= 12'd0;

        r_acc <= 36'd0;
        g_acc <= 36'd0;
        b_acc <= 36'd0;

        next_r_acc <= 36'd0;
        next_g_acc <= 36'd0;
    end
    else
    begin

        fifo_rd_en <= 1'b0;
        o_valid    <= 1'b0;
        case(state)

IDLE:
begin
    if(!fifo_empty)
    begin
        r_reg <= fifo_dout[35:24];
        g_reg <= fifo_dout[23:12];
        b_reg <= fifo_dout[11:0];

        r_p0 <= $signed({1'b0,fifo_dout[35:24]}) * coeff_mem[0];
        r_p1 <= $signed({1'b0,fifo_dout[23:12]}) * coeff_mem[1];
        r_p2 <= $signed({1'b0,fifo_dout[11:0]})  * coeff_mem[2];

        g_p0 <= $signed({1'b0,fifo_dout[35:24]}) * coeff_mem[3];
        g_p1 <= $signed({1'b0,fifo_dout[23:12]}) * coeff_mem[4];

        g_p2 <= $signed({1'b0,fifo_dout[11:0]})  * coeff_mem[5];

        fifo_rd_en <= 1'b1;

        state <= FILL;
    end
end
FILL:
begin
    // Current pixel

    r_acc <= r_p0 + r_p1 + r_p2;
    g_acc <= g_p0 + g_p1 + g_p2;

    b_p0 <= $signed({1'b0,r_reg}) * coeff_mem[6];
    b_p1 <= $signed({1'b0,g_reg}) * coeff_mem[7];
    b_p2 <= $signed({1'b0,b_reg}) * coeff_mem[8];

    // Next pixel fetch + R multiplications

    if(!fifo_empty)
    begin
        next_r_reg <= fifo_dout[35:24];
        next_g_reg <= fifo_dout[23:12];
        next_b_reg <= fifo_dout[11:0];

        next_r_p0 <= $signed({1'b0,fifo_dout[35:24]}) * coeff_mem[0];
        next_r_p1 <= $signed({1'b0,fifo_dout[23:12]}) * coeff_mem[1];
        next_r_p2 <= $signed({1'b0,fifo_dout[11:0]})  * coeff_mem[2];

        next_g_p0 <= $signed({1'b0,fifo_dout[35:24]}) * coeff_mem[3];
        next_g_p1 <= $signed({1'b0,fifo_dout[23:12]}) * coeff_mem[4];
        next_g_p2 <= $signed({1'b0,fifo_dout[11:0]})  * coeff_mem[5];

        

        fifo_rd_en <= 1'b1;
    end

    state <= RUN;
end
RUN:
begin
    // Output current pixel

    o_r <= sat12(r_acc);
    o_g <= sat12(g_acc);
    o_b <= sat12(b_p0 + b_p1 + b_p2);

    o_valid <= 1'b1;

    // Move next pixel -> current pixel

    r_reg <= next_r_reg;
    g_reg <= next_g_reg;
    b_reg <= next_b_reg;

    r_p0 <= next_r_p0;
    r_p1 <= next_r_p1;
    r_p2 <= next_r_p2;

    // Start next pixel G multiplications

    g_p0 <= $signed({1'b0,next_r_reg}) * coeff_mem[3];
    g_p1 <= $signed({1'b0,next_g_reg}) * coeff_mem[4];
    g_p2 <= $signed({1'b0,next_b_reg}) * coeff_mem[5];

    state <= FILL;
end
default:
    state <= IDLE;

endcase
        
    end
end

endmodule