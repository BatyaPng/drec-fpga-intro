module sa #(
    parameter SIZE = 4,
    parameter A_WIDTH = 16,
    parameter C_WIDTH = A_WIDTH + A_WIDTH + $clog2(SIZE)
) (
    input  logic clk,

    input  logic [A_WIDTH-1:0] i_a     [SIZE],
    input  logic               i_a_vld [SIZE],

    input  logic               i_c_vld [SIZE],

    input  logic               i_we,

    output logic [C_WIDTH-1:0] o_c     [SIZE],
    output logic               o_c_vld [SIZE]
);

logic grid_we [SIZE];

generate
    for (genvar j = 0; j < SIZE; j++) begin: gen_we
        assign grid_we[j] = i_we;
    end
endgenerate

sa_grid #(
    .SIZE    (SIZE    ),
    .A_WIDTH (A_WIDTH ),
    .C_WIDTH (C_WIDTH )
) u_sa_grid (
    .clk     (clk     ),

    .i_a     (i_a     ),
    .i_a_vld (i_a_vld ),

    .i_c_vld (i_c_vld ),
    .i_we    (grid_we ),

    .o_c     (o_c     ),
    .o_c_vld (o_c_vld )
);

endmodule
