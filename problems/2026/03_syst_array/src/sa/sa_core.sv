module sa_core #(
    parameter SIZE = 4,
    parameter A_WIDTH = 16,
    parameter C_WIDTH = A_WIDTH + A_WIDTH + $clog2(SIZE)
) (
    input  logic clk,
    input  logic rst_n,

    input  logic [A_WIDTH-1:0] i_a     [SIZE],
    input  logic               i_a_vld [SIZE],

    input  logic               i_c_vld [SIZE],

    input  logic               i_we,

    output logic [C_WIDTH-1:0] o_c     [SIZE],
    output logic               o_c_vld [SIZE]
);

logic [A_WIDTH-1:0] grid_a     [SIZE];
logic               grid_a_vld [SIZE];
logic               grid_c_vld [SIZE];
logic               fsm_we     [SIZE];
logic               grid_we    [SIZE];
logic [C_WIDTH-1:0] grid_o_c     [SIZE];
logic               grid_o_c_vld [SIZE];

generate
    for (genvar i = 0; i < SIZE; i++) begin: gen_skew
        sa_sr #(
            .WIDTH (A_WIDTH),
            .DEPTH (i      )
        ) u_sr_a (
            .clk    (clk          ),
            .rst_n  (rst_n        ),

            .i_data (i_a[i]       ),
            .i_vld  (i_a_vld[i]   ),

            .o_data (grid_a[i]    ),
            .o_vld  (grid_a_vld[i])
        );

        sa_sr #(
            .WIDTH (1),
            .DEPTH (i)
        ) u_sr_c (
            .clk    (clk          ),
            .rst_n  (rst_n        ),

            .i_data (1'b0         ),
            .i_vld  (i_c_vld[i]   ),

            .o_data (             ),
            .o_vld  (grid_c_vld[i])
        );
    end
endgenerate

sa_pipe_idle_we_fsm #(
    .SIZE (SIZE)
) u_sa_pipe_idle_we_fsm (
    .clk     (clk       ),
    .rst_n   (rst_n     ),

    .i_we    (i_we      ),
    .i_a_vld (i_a_vld[0]),

    .o_we    (fsm_we    )
);

generate
    for (genvar j = 0; j < SIZE; j++) begin: gen_we_dly
        sa_sr #(
            .WIDTH (1),
            .DEPTH (j)
        ) u_sr_we (
            .clk    (clk       ),
            .rst_n  (rst_n     ),

            .i_data (1'b0      ),
            .i_vld  (fsm_we[j] ),

            .o_data (          ),
            .o_vld  (grid_we[j])
        );
    end
endgenerate

sa_pipe_grid #(
    .SIZE    (SIZE   ),
    .A_WIDTH (A_WIDTH),
    .C_WIDTH (C_WIDTH)
) u_sa_pipe_grid (
    .clk     (clk         ),
    .rst_n   (rst_n       ),

    .i_a     (grid_a      ),
    .i_a_vld (grid_a_vld  ),

    .i_c_vld (grid_c_vld  ),
    .i_we    (grid_we     ),

    .o_c     (grid_o_c    ),
    .o_c_vld (grid_o_c_vld)
);

generate
    for (genvar j = 0; j < SIZE; j++) begin: gen_deskew
        sa_sr #(
            .WIDTH (C_WIDTH     ),
            .DEPTH (SIZE - 1 - j)
        ) u_sr_o (
            .clk    (clk            ),
            .rst_n  (rst_n          ),

            .i_data (grid_o_c[j]    ),
            .i_vld  (grid_o_c_vld[j]),

            .o_data (o_c[j]         ),
            .o_vld  (o_c_vld[j]     )
        );
    end
endgenerate

endmodule
