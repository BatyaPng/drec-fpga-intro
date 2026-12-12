module credit_slice #(
    // Width of data
    parameter DWIDTH = 0,
    // Number FF's from M to S FIFO
    parameter L = 4,
    // Depts of S FIFO
    parameter S_DEPTH = 2 * L + 1
) (
    input  logic clk,
    input  logic rst_n,

    input  logic i_vld,
    output logic o_rdy,
    input  logic [DWIDTH-1:0] i_data,

    output logic o_vld,
    input  logic i_rdy,
    output logic [DWIDTH-1:0] o_data
);

if (S_DEPTH < 2) begin: gen_s_depth_check
    $error("Depth of Slave FIFO must be greater 1");
end

logic fire_i, fire_o;

localparam CNT_WIDTH = $clog2(S_DEPTH + 1);

logic credit_cnt_inc, credit_cnt_dec;
logic [CNT_WIDTH-1:0] credit_cnt_next, credit_cnt_d;

logic [L-1:0] pipe_link_update_d;
logic [L-1:0] pipe_link_vld_d;
logic [L-1:0][DWIDTH-1:0] pipe_link_data_d;

// M side {{{

assign o_rdy = credit_cnt_d != '0 || credit_cnt_inc;

assign fire_i = o_rdy && i_vld;

// }}}

// Credit counter {{{

assign credit_cnt_inc = pipe_link_update_d[0];

assign credit_cnt_dec = fire_i;

assign credit_cnt_next = credit_cnt_d + credit_cnt_inc - credit_cnt_dec;

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        credit_cnt_d <= S_DEPTH;
    else
        credit_cnt_d <= credit_cnt_next;
end

// }}}

// Pipe link {{{

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        pipe_link_vld_d <= '0;
    else
        pipe_link_vld_d <= {pipe_link_vld_d[L-2:0], fire_i};
end

always_ff @(posedge clk)
    pipe_link_data_d <= {pipe_link_data_d[L-2:0], i_data};

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        pipe_link_update_d <= '0;
    else
        pipe_link_update_d <= {fire_o, pipe_link_update_d[L-1:1]};
end

// }}}

// S FIFO {{{

generic_fifo #(
    .DATA_WIDTH(DWIDTH),
    .DEPTH(S_DEPTH)
) fifo_inst (
    .clk   (clk   ),
    .rst_n (rst_n ),

    .i_wr_data(pipe_link_data_d[L-1]),
    .i_wr_vld (pipe_link_vld_d[L-1]),
    .o_wr_rdy (),

    .o_rd_data(o_data),
    .o_rd_vld (o_vld ),
    .i_rd_rdy (i_rdy )
);

assign fire_o = o_vld && i_rdy;

// }}}

endmodule
