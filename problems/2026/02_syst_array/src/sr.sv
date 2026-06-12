module sr #(
    parameter WIDTH = 16
) (
    input  logic clk,
    input  logic rst_n,

    input  logic [WIDTH-1:0] i_data,
    input  logic             i_vld,

    output logic [WIDTH-1:0] o_data,
    output logic             o_vld
);

logic [WIDTH-1:0] data_ff [2];
logic             vld_ff  [2];

always_ff @(posedge clk)
    data_ff <= {i_data, data_ff[0]};

always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
        vld_ff <= {1'b0, 1'b0};
    else
        vld_ff <= {i_vld, vld_ff[0]};
end

assign o_data = data_ff[1];
assign o_vld  = vld_ff [1];

endmodule
