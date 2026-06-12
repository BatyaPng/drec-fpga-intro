module sr #(
    parameter WIDTH = 16,
    parameter DEPTH = 1
) (
    input  logic clk,
    input  logic rst_n,

    input  logic [WIDTH-1:0] i_data,
    input  logic             i_vld,

    output logic [WIDTH-1:0] o_data,
    output logic             o_vld
);

logic [DEPTH:0][WIDTH-1:0] data_ff;
logic [DEPTH:0]            vld_ff ;

always_ff @(posedge clk)
    data_ff <= {data_ff[DEPTH-1:0], i_data};

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        vld_ff <= {DEPTH{1'b0}};
    else
        vld_ff <= {vld_ff[DEPTH-1:0], i_vld};
end

assign o_data = data_ff[DEPTH];
assign o_vld  = vld_ff [DEPTH];

endmodule
