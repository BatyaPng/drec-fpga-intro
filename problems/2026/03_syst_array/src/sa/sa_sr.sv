module sa_sr #(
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

localparam N = DEPTH > 0 ? DEPTH : 1;

logic [N:0][WIDTH-1:0]   data_dly;
logic [N:0]              vld_dly;

logic [N-1:0][WIDTH-1:0] data_ff;
logic [N-1:0]            vld_ff;

assign data_dly = {data_ff, i_data};
assign vld_dly  = {vld_ff, i_vld};

always_ff @(posedge clk)
    data_ff <= data_dly[N-1:0];

always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)
        vld_ff <= '0;
    else
        vld_ff <= vld_dly[N-1:0];

assign o_data = data_dly[DEPTH];
assign o_vld  = vld_dly[DEPTH];

endmodule
