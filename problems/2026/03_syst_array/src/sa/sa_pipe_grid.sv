module sa_pipe_grid #(
    parameter SIZE = 4,
    parameter A_WIDTH = 16,
    parameter C_WIDTH = A_WIDTH + A_WIDTH + $clog2(SIZE)
) (
    input  logic clk,
    input  logic rst_n,

    input  logic [A_WIDTH-1:0] i_a     [SIZE],
    input  logic               i_a_vld [SIZE],

    input  logic               i_c_vld [SIZE],
    input  logic               i_we    [SIZE],

    output logic [C_WIDTH-1:0] o_c     [SIZE],
    output logic               o_c_vld [SIZE]
);

logic               pe_a_vld [SIZE][SIZE+1];
logic [A_WIDTH-1:0] pe_a     [SIZE][SIZE+1];

logic               pe_c_vld [SIZE+1][SIZE];
logic [C_WIDTH-1:0] pe_c     [SIZE+1][SIZE];

logic               pe_we    [SIZE+1][SIZE];

generate
    for (genvar i = 0; i < SIZE; i++) begin: gen_left
        assign pe_a_vld[i][0] = i_a_vld[i];
        assign pe_a[i][0]     = i_a[i];
    end
endgenerate

generate
    for (genvar j = 0; j < SIZE; j++) begin: gen_top_bottom
        assign pe_c_vld[0][j] = i_c_vld[j];
        assign pe_c[0][j]     = '0;
        assign pe_we[0][j]    = i_we[j];

        assign o_c_vld[j]     = pe_c_vld[SIZE][j];
        assign o_c[j]         = pe_c[SIZE][j];
    end
endgenerate

generate
    for (genvar i = 0; i < SIZE; i++) begin: gen_pe_row
        for (genvar j = 0; j < SIZE; j++) begin: gen_pe_col
            pe_pipe #(
                .A_WIDTH (A_WIDTH),
                .C_WIDTH (C_WIDTH)
            ) u_pe_pipe (
                .clk     (clk             ),
                .rst_n   (rst_n           ),

                .i_we    (pe_we[i][j]     ),
                .o_we    (pe_we[i+1][j]   ),

                .i_c_vld (pe_c_vld[i][j]  ),
                .i_c     (pe_c[i][j]      ),
                .o_c_vld (pe_c_vld[i+1][j]),
                .o_c     (pe_c[i+1][j]    ),

                .i_a_vld (pe_a_vld[i][j]  ),
                .i_a     (pe_a[i][j]      ),
                .o_a_vld (pe_a_vld[i][j+1]),
                .o_a     (pe_a[i][j+1]    )
            );
        end
    end
endgenerate

endmodule
