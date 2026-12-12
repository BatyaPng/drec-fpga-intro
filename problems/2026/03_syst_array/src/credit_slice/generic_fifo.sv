module generic_fifo #(
    parameter DATA_WIDTH = 16,
    parameter DEPTH      = 1
)(
    input  logic                  clk,
    input  logic                  rst_n,

    // Write Port
    input  logic [DATA_WIDTH-1:0] i_wr_data,
    input  logic                  i_wr_vld,
    output logic                  o_wr_rdy,

    // Read Port
    output logic [DATA_WIDTH-1:0] o_rd_data,
    output logic                  o_rd_vld,
    input  logic                  i_rd_rdy
);

localparam ADDR_WIDTH = $clog2(DEPTH);

logic [DATA_WIDTH-1:0] mem [DEPTH];

logic wr_en, rd_en;
logic [ADDR_WIDTH-1:0] wr_ptr_next, rd_ptr_next;
logic [ADDR_WIDTH-1:0] wr_ptr_ff, rd_ptr_ff;

logic [ADDR_WIDTH:0] count_ff;

assign wr_en = i_wr_vld && o_wr_rdy;
assign rd_en = i_rd_rdy && o_rd_vld;

assign o_rd_vld = (count_ff != 0);
assign o_wr_rdy = (count_ff != DEPTH);

// Counter {{{

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        count_ff <= '0;
    else
        count_ff <= count_ff + wr_en - rd_en;
end

// }}}

// Pointers {{{

assign wr_ptr_next = (wr_ptr_ff == DEPTH - 1) ? '0 : (wr_ptr_ff + 1'b1);
assign rd_ptr_next = (rd_ptr_ff == DEPTH - 1) ? '0 : (rd_ptr_ff + 1'b1);

always_ff @(posedge clk, negedge rst_n) begin
    if (!rst_n) begin
        wr_ptr_ff <= '0;
        rd_ptr_ff <= '0;
    end else begin
        if (wr_en)
            wr_ptr_ff <= wr_ptr_next;
        if (rd_en)
            rd_ptr_ff <= rd_ptr_next;
    end
end

// }}}

// Memory {{{

always_ff @(posedge clk) begin
    if (wr_en) begin
        mem[wr_ptr_ff] <= i_wr_data;
    end
end

assign o_rd_data = mem[rd_ptr_ff];

// }}}

endmodule
