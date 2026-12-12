module sa_stub #(
    parameter SIZE      = 4,
    parameter A_WIDTH   = 16,
    parameter C_WIDTH   = A_WIDTH + A_WIDTH + $clog2(SIZE),
    parameter IN_WIDTH  = (SIZE * A_WIDTH + 1 + 7) / 8 * 8,
    parameter OUT_WIDTH = SIZE * C_WIDTH
) (
    input  logic clk,
    input  logic rst_n,

    input  logic                 s_axis_tvalid,
    output logic                 s_axis_tready,
    input  logic [IN_WIDTH-1:0]  s_axis_tdata,

    output logic                 m_axis_tvalid,
    input  logic                 m_axis_tready,
    output logic [OUT_WIDTH-1:0] m_axis_tdata
);

sa_pipe #(
    .SIZE    (SIZE   ),
    .A_WIDTH (A_WIDTH),
    .C_WIDTH (C_WIDTH)
) u_sa_pipe (
    .clk   (clk                           ),
    .rst_n (rst_n                         ),

    .i_a   (s_axis_tdata[SIZE*A_WIDTH-1:0]),
    .i_we  (s_axis_tdata[SIZE*A_WIDTH]    ),
    .i_vld (s_axis_tvalid                 ),
    .o_rdy (s_axis_tready                 ),

    .o_c   (m_axis_tdata                  ),
    .o_vld (m_axis_tvalid                 ),
    .i_rdy (m_axis_tready                 )
);

endmodule
