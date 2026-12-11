module sa_idle_b #(
    parameter SIZE = 4,
    parameter A_WIDTH = 16,
    parameter C_WIDTH = A_WIDTH + A_WIDTH + $clog2(SIZE)
) (
    input  logic clk,
    input  logic rst_n,

    // row
    input  logic [A_WIDTH-1:0] i_a     [SIZE],
    input  logic               i_a_vld [SIZE],

    // column
    input  logic               i_c_vld [SIZE],

    // write enable: high with every b vector, idle allowed
    input  logic               i_we,

    output logic [C_WIDTH-1:0] o_c     [SIZE],
    output logic               o_c_vld [SIZE]
);

// we fsm inst
logic grid_we [SIZE];

we_fsm #(
    .SIZE    (SIZE      )
) u_we_fsm (
    .clk     (clk       ),
    .rst_n   (rst_n     ),

    .i_we    (i_we      ),
    .i_a_vld (i_a_vld[0]),

    .o_we    (grid_we   )
);

// grid inst
sa_grid #(
    .SIZE    (SIZE      ),
    .A_WIDTH (A_WIDTH   ),
    .C_WIDTH (C_WIDTH   )
) u_sa_grid (
    .clk     (clk       ),

    .i_a     (i_a       ),
    .i_a_vld (i_a_vld   ),

    .i_c_vld (i_c_vld   ),
    .i_we    (grid_we   ),

    .o_c     (o_c       ),
    .o_c_vld (o_c_vld   )
);

endmodule
