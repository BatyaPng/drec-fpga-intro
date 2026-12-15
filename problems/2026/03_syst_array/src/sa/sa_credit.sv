module sa_credit #(
    parameter SIZE      = 4,
    parameter A_WIDTH   = 16,
    parameter C_WIDTH   = A_WIDTH + A_WIDTH + $clog2(SIZE),
    parameter BUF_DEPTH = 4 * SIZE
) (
    input  logic clk,
    input  logic rst_n,

    input  logic [SIZE-1:0][A_WIDTH-1:0] i_a,
    input  logic                         i_we,
    input  logic                         i_vld,
    output logic                         o_rdy,

    output logic [SIZE-1:0][C_WIDTH-1:0] o_c,
    output logic                         o_vld,
    input  logic                         i_rdy
);

localparam CNT_WIDTH = $clog2(BUF_DEPTH + 1);

logic                         fire;
logic                         fire_c;
logic                         fire_o;

logic [CNT_WIDTH-1:0]         credit_ff;

logic [A_WIDTH-1:0]           core_a       [SIZE];
logic                         core_a_vld   [SIZE];
logic                         core_c_vld   [SIZE];
logic [C_WIDTH-1:0]           core_o_c     [SIZE];
logic                         core_o_c_vld [SIZE];

logic [SIZE-1:0][C_WIDTH-1:0] row_c;

assign o_rdy  = i_we || credit_ff != '0;
assign fire   = i_vld && o_rdy;
assign fire_c = fire && !i_we;
assign fire_o = o_vld && i_rdy;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        credit_ff <= CNT_WIDTH'(BUF_DEPTH);
    else
        credit_ff <= credit_ff + fire_o - fire_c;

generate
    for (genvar i = 0; i < SIZE; i++) begin: gen_core_io
        assign core_a[i]     = i_a[i];
        assign core_a_vld[i] = fire;
        assign core_c_vld[i] = fire_c;
        assign row_c[i]      = core_o_c[i];
    end
endgenerate

sa_core #(
    .SIZE    (SIZE   ),
    .A_WIDTH (A_WIDTH),
    .C_WIDTH (C_WIDTH)
) u_sa_core (
    .clk     (clk         ),
    .rst_n   (rst_n       ),

    .i_a     (core_a      ),
    .i_a_vld (core_a_vld  ),

    .i_c_vld (core_c_vld  ),

    .i_we    (i_we        ),

    .o_c     (core_o_c    ),
    .o_c_vld (core_o_c_vld)
);

generic_fifo #(
    .DATA_WIDTH (SIZE * C_WIDTH),
    .DEPTH      (BUF_DEPTH     )
) u_out_buf (
    .clk       (clk            ),
    .rst_n     (rst_n          ),

    .i_wr_data (row_c          ),
    .i_wr_vld  (core_o_c_vld[0]),
    .o_wr_rdy  (               ),

    .o_rd_data (o_c            ),
    .o_rd_vld  (o_vld          ),
    .i_rd_rdy  (i_rdy          )
);

endmodule
