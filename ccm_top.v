
`timescale 1ns/1ps

module ccm_top
(
    //--------------------------------------------------
    // Pixel Domain
    //--------------------------------------------------
   
    

    input  wire        i_valid,
    input  wire [11:0] i_r,
    input  wire [11:0] i_g,
    input  wire [11:0] i_b,

    output wire        fifo_full,

    //--------------------------------------------------
    // CCM Domain
    //--------------------------------------------------
    input  wire        ccm_clk,
    input  wire        ccm_rst_n,

    //--------------------------------------------------
    // Coefficients
    //--------------------------------------------------
    input  wire        coeff_wr,
    input  wire [3:0]  coeff_addr,
    input  wire signed [15:0] coeff_data,

    //--------------------------------------------------
    // Output
    //--------------------------------------------------
    output wire        o_valid,
    output wire [11:0] o_r,
    output wire [11:0] o_g,
    output wire [11:0] o_b
);

    //--------------------------------------------------
    // FIFO Signals
    //--------------------------------------------------

   // reg [35:0] fifo_din;
    wire [35:0] fifo_dout;
     wire   [35:0] fifo_din;
    wire fifo_empty;
    wire fifo_rd_en;
assign fifo_din = {i_r, i_g, i_b};
   /* always @(posedge ccm_clk or negedge ccm_rst_n)
begin
    if(!ccm_rst_n)
        fifo_din <= 36'd0;
    else
        fifo_din <= {i_r, i_g, i_b};
end */

    //--------------------------------------------------
    // Async FIFO
    //--------------------------------------------------

    async_fifo #(
        .DATA_WIDTH (36),
        .ADDR_WIDTH (10)
    ) u_async_fifo (
        .wr_clk   (ccm_clk),
        .wr_rst_n (ccm_rst_n),
        .wr_en    (i_valid),
        .din      (fifo_din),
        .full     (fifo_full),

        .rd_clk   (ccm_clk),
        .rd_rst_n (ccm_rst_n),
        .rd_en    (fifo_rd_en),
        .dout     (fifo_dout),
        .empty    (fifo_empty)
    );

    //--------------------------------------------------
    // CCM Engine
    //--------------------------------------------------

    ccm_engine u_ccm_engine (
        .clk        (ccm_clk),
        .rst_n      (ccm_rst_n),

        .fifo_empty (fifo_empty),
        .fifo_rd_en (fifo_rd_en),
        .fifo_dout  (fifo_dout),

        .coeff_wr   (coeff_wr),
        .coeff_addr (coeff_addr),
        .coeff_data (coeff_data),

        .o_valid    (o_valid),
        .o_r        (o_r),
        .o_g        (o_g),
        .o_b        (o_b)
    );

endmodule