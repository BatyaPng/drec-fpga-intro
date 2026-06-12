module delay_line #(
    parameter WIDTH = 16,
    parameter SIZE  = 4
) (
    input  logic clk,
    input  logic rst_n,

    input  logic [SIZE-1:0][WIDTH-1:0] i_col,
    input  logic                       i_col_v,

    output logic [SIZE-1:0][WIDTH-1:0] o_col,
    output logic [SIZE-1:0]            o_col_v
);

logic [SIZE-1:0][WIDTH-1:0] col_del;
logic [SIZE-1:0]            col_v_del;

always_ff @(posedge clk)
    col_del[0] <= i_col[0];

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        col_v_del[0] <= 1'b0;
    else
        col_v_del[0] <= i_col_v;
end

generate
    for (genvar i = 1; i < SIZE-1; i++) begin: gen_sr
        sr #(
            .WIDTH(WIDTH),
            .DEPTH(i)
         ) sr (
            .clk   (clk),
            .rst_n (rst_n),

            .i_data(i_col[i]),
            .i_vld (i_col_v),

            .o_data(col_del[i]),
            .o_vld (col_v_del[i])
        );
    end
endgenerate

assign o_col   = col_del;
assign o_col_v = col_v_del;

endmodule
