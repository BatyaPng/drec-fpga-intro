module sa #(
    parameter SIZE = 4,
    parameter A_WIDTH = 16,
    parameter C_WIDTH = A_WIDTH + A_WIDTH + $clog2(SIZE)
) (
    input  logic clk,

    // row
    input  logic [A_WIDTH-1:0] i_a     [SIZE],
    input  logic               i_a_vld [SIZE],

    // column
    input  logic               i_c_vld [SIZE],

    // write enable: one pulse on the last b vector
    input  logic               i_we,

    output logic [C_WIDTH-1:0] o_c     [SIZE],
    output logic               o_c_vld [SIZE]
);

// same we for all columns
logic grid_we [SIZE];

generate
    for (genvar j = 0; j < SIZE; j++) begin: gen_we
        assign grid_we[j] = i_we;
    end
endgenerate

// grid inst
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
