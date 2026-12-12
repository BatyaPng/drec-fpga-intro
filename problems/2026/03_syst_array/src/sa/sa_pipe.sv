module sa_pipe #(
    parameter SIZE      = 4,
    parameter A_WIDTH   = 16,
    parameter C_WIDTH   = A_WIDTH + A_WIDTH + $clog2(SIZE),
    parameter L         = 4,
    parameter S_DEPTH   = 2 * L + 1,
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

logic [SIZE*A_WIDTH:0]        in_data;
logic                         in_vld;
logic                         in_rdy;

logic [SIZE-1:0][C_WIDTH-1:0] out_c;
logic                         out_vld;
logic                         out_rdy;

credit_slice #(
    .DWIDTH  (SIZE * A_WIDTH + 1),
    .L       (L                 ),
    .S_DEPTH (S_DEPTH           )
) u_in_link (
    .clk    (clk),
    .rst_n  (rst_n),

    .i_vld  (i_vld      ),
    .o_rdy  (o_rdy      ),
    .i_data ({i_we, i_a}),

    .o_vld  (in_vld),
    .i_rdy  (in_rdy),
    .o_data (in_data    )
);

sa_credit #(
    .SIZE      (SIZE     ),
    .A_WIDTH   (A_WIDTH  ),
    .C_WIDTH   (C_WIDTH  ),
    .BUF_DEPTH (BUF_DEPTH)
) u_sa_credit (
    .clk   (clk                      ),
    .rst_n (rst_n                    ),

    .i_a   (in_data[SIZE*A_WIDTH-1:0]),
    .i_we  (in_data[SIZE*A_WIDTH]    ),
    .i_vld (in_vld                   ),
    .o_rdy (in_rdy                   ),

    .o_c   (out_c                    ),
    .o_vld (out_vld                  ),
    .i_rdy (out_rdy                  )
);

credit_slice #(
    .DWIDTH  (SIZE * C_WIDTH),
    .L       (L             ),
    .S_DEPTH (S_DEPTH       )
) u_out_link (
    .clk    (clk),
    .rst_n  (rst_n),

    .i_vld  (out_vld),
    .o_rdy  (out_rdy),
    .i_data (out_c),

    .o_vld  (o_vld  ),
    .i_rdy  (i_rdy  ),
    .o_data (o_c    )
);

endmodule
