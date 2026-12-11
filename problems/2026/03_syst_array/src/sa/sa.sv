module sa #(
    parameter SIZE       = 4,
    parameter A_WIDTH    = 16,
    parameter C_WIDTH    = A_WIDTH + A_WIDTH + $clog2(SIZE),
    parameter L          = 4,
    parameter ADDR_WIDTH = 4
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

localparam IN_WIDTH  = SIZE * A_WIDTH + 1;
localparam OUT_WIDTH = SIZE * C_WIDTH;
localparam DEPTH     = 2**ADDR_WIDTH;
localparam CNT_WIDTH = ADDR_WIDTH + 1;

logic [IN_WIDTH-1:0]          in_data;
logic                         in_vld;
logic                         in_rdy;
logic                         in_we;
logic [SIZE-1:0][A_WIDTH-1:0] in_a;

logic                         fire;
logic                         fire_c;

logic [CNT_WIDTH-1:0]         credit_ff;

logic [A_WIDTH-1:0]           core_a       [SIZE];
logic                         core_a_vld   [SIZE];
logic                         core_c_vld   [SIZE];
logic [C_WIDTH-1:0]           core_o_c     [SIZE];
logic                         core_o_c_vld [SIZE];

logic [SIZE-1:0][C_WIDTH-1:0] row_c;

logic [OUT_WIDTH-1:0]         buf_c;
logic                         buf_vld;
logic                         buf_rdy;
logic                         buf_fire;

pipe_link #(
    .WIDTH      (IN_WIDTH  ),
    .L          (L         ),
    .ADDR_WIDTH (ADDR_WIDTH)
) u_in_link (
    .clk    (clk        ),
    .rst_n  (rst_n      ),

    .i_data ({i_we, i_a}),
    .i_vld  (i_vld      ),
    .o_rdy  (o_rdy      ),

    .o_data (in_data    ),
    .o_vld  (in_vld     ),
    .i_rdy  (in_rdy     )
);

assign {in_we, in_a} = in_data;

assign in_rdy   = in_we || credit_ff != '0;
assign fire     = in_vld && in_rdy;
assign fire_c   = fire && !in_we;
assign buf_fire = buf_vld && buf_rdy;

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        credit_ff <= CNT_WIDTH'(DEPTH);
    else
        credit_ff <= credit_ff + CNT_WIDTH'(buf_fire) - CNT_WIDTH'(fire_c);

generate
    for (genvar i = 0; i < SIZE; i++) begin: gen_core_io
        assign core_a[i]     = in_a[i];
        assign core_a_vld[i] = fire;
        assign core_c_vld[i] = fire_c;
        assign row_c[i]      = core_o_c[i];
    end
endgenerate

sa_idle_b #(
    .SIZE    (SIZE   ),
    .A_WIDTH (A_WIDTH),
    .C_WIDTH (C_WIDTH)
) u_sa_idle_b (
    .clk     (clk         ),

    .i_a     (core_a      ),
    .i_a_vld (core_a_vld  ),

    .i_c_vld (core_c_vld  ),

    .i_we    (in_we       ),

    .o_c     (core_o_c    ),
    .o_c_vld (core_o_c_vld)
);

fifo #(
    .DATA_WIDTH (OUT_WIDTH ),
    .ADDR_WIDTH (ADDR_WIDTH)
) u_out_buf (
    .clk       (clk            ),
    .rst_n     (rst_n          ),

    .i_wr_data (row_c          ),
    .i_wr_vld  (core_o_c_vld[0]),
    .o_wr_rdy  (               ),

    .o_rd_data (buf_c          ),
    .o_rd_vld  (buf_vld        ),
    .i_rd_rdy  (buf_rdy        )
);

pipe_link #(
    .WIDTH      (OUT_WIDTH ),
    .L          (L         ),
    .ADDR_WIDTH (ADDR_WIDTH)
) u_out_link (
    .clk    (clk    ),
    .rst_n  (rst_n  ),

    .i_data (buf_c  ),
    .i_vld  (buf_vld),
    .o_rdy  (buf_rdy),

    .o_data (o_c    ),
    .o_vld  (o_vld  ),
    .i_rdy  (i_rdy  )
);

endmodule
