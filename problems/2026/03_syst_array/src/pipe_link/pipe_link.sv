module pipe_link #(
    parameter WIDTH      = 16,
    parameter L          = 4,
    parameter ADDR_WIDTH = 4
) (
    input  logic clk,
    input  logic rst_n,

    input  logic [WIDTH-1:0] i_data,
    input  logic             i_vld,
    output logic             o_rdy,

    output logic [WIDTH-1:0] o_data,
    output logic             o_vld,
    input  logic             i_rdy
);

localparam DEPTH     = 2**ADDR_WIDTH;
localparam CNT_WIDTH = ADDR_WIDTH + 1;

logic                    fire_i;
logic                    fire_o;

logic [CNT_WIDTH-1:0]    credit_ff;

logic [L:0][WIDTH-1:0]   fwd_data_dly;
logic [L:0]              fwd_vld_dly;
logic [L:0]              bwd_upd_dly;

logic [L-1:0][WIDTH-1:0] fwd_data_ff;
logic [L-1:0]            fwd_vld_ff;
logic [L-1:0]            bwd_upd_ff;

assign o_rdy  = credit_ff != '0;
assign fire_i = i_vld && o_rdy;
assign fire_o = o_vld && i_rdy;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        credit_ff <= CNT_WIDTH'(DEPTH);
    else
        credit_ff <= credit_ff + CNT_WIDTH'(bwd_upd_dly[L]) - CNT_WIDTH'(fire_i);

assign fwd_data_dly = {fwd_data_ff, i_data};
assign fwd_vld_dly  = {fwd_vld_ff, fire_i};
assign bwd_upd_dly  = {bwd_upd_ff, fire_o};

always_ff @(posedge clk)
    fwd_data_ff <= fwd_data_dly[L-1:0];

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        fwd_vld_ff <= '0;
    else
        fwd_vld_ff <= fwd_vld_dly[L-1:0];

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        bwd_upd_ff <= '0;
    else
        bwd_upd_ff <= bwd_upd_dly[L-1:0];

fifo #(
    .DATA_WIDTH (WIDTH     ),
    .ADDR_WIDTH (ADDR_WIDTH)
) u_fifo (
    .clk       (clk            ),
    .rst_n     (rst_n          ),

    .i_wr_data (fwd_data_dly[L]),
    .i_wr_vld  (fwd_vld_dly[L] ),
    .o_wr_rdy  (               ),

    .o_rd_data (o_data         ),
    .o_rd_vld  (o_vld          ),
    .i_rd_rdy  (i_rdy          )
);

endmodule
