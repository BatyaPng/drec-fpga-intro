module pipe_link_tb;

localparam WIDTH      = 16;
localparam L          = 4;
localparam ADDR_WIDTH = 4;
localparam DEPTH      = 2**ADDR_WIDTH;
localparam N_TX       = 3000;

logic clk;  initial clk = 0; always #1 clk = ~clk;

logic rst_n = 0;

logic [WIDTH-1:0] i_data = '0;
logic             i_vld  = 0;
logic             o_rdy;

logic [WIDTH-1:0] o_data;
logic             o_vld;
logic             i_rdy  = 0;

pipe_link #(
    .WIDTH      (WIDTH     ),
    .L          (L         ),
    .ADDR_WIDTH (ADDR_WIDTH)
) u_pipe_link (
    .clk    (clk   ),
    .rst_n  (rst_n ),

    .i_data (i_data),
    .i_vld  (i_vld ),
    .o_rdy  (o_rdy ),

    .o_data (o_data),
    .o_vld  (o_vld ),
    .i_rdy  (i_rdy )
);

int tx_cnt  = 0;
int rx_cnt  = 0;
int err_cnt = 0;

logic [WIDTH-1:0] gold_q [$];

function automatic bit full_speed();
    return tx_cnt >= 2 * N_TX / 3;
endfunction

always @(posedge clk)
    if (rst_n && (!i_vld || o_rdy)) begin
        if (i_vld)
            tx_cnt++;

        i_vld  <= tx_cnt < N_TX && (full_speed() || $urandom_range(0, 3) != 0);
        i_data <= WIDTH'($urandom);
    end

always @(posedge clk)
    if (tx_cnt < N_TX / 3)
        i_rdy <= $urandom_range(0, 3) == 0;
    else
        i_rdy <= full_speed() || $urandom_range(0, 3) != 0;

always @(negedge clk)
    if (rst_n) begin
        if (i_vld && o_rdy)
            gold_q.push_back(i_data);

        if (o_vld && i_rdy) begin
            if (gold_q.size() == 0) begin
                err_cnt++;
                $error("EXTRA o_data=%0h", o_data);
            end
            else begin
                logic [WIDTH-1:0] gold = gold_q.pop_front();
                if (o_data !== gold) begin
                    err_cnt++;
                    $error("MISMATCH #%0d: dut=%0h golden=%0h", rx_cnt, o_data, gold);
                end
                rx_cnt++;
            end
        end

        if (u_pipe_link.u_fifo.i_wr_vld && !u_pipe_link.u_fifo.o_wr_rdy) begin
            err_cnt++;
            $error("FIFO OVERFLOW");
        end

        if (full_speed() && tx_cnt > 2 * N_TX / 3 + 2 * L + 2 && i_vld && !o_rdy) begin
            err_cnt++;
            $error("NO CREDIT at full speed");
        end
    end

initial begin
    $dumpfile("dump.vcd");
    $dumpvars;

    repeat (4) @(posedge clk);
    rst_n <= 1;

    for (int t = 0; t < 100 * N_TX && rx_cnt != N_TX; t++)
        @(posedge clk);

    repeat (4 * L) @(posedge clk);

    if (gold_q.size() != 0 || rx_cnt != N_TX) begin
        err_cnt++;
        $error("MISSING: sent %0d, got %0d", tx_cnt, rx_cnt);
    end

    if (u_pipe_link.credit_ff != DEPTH) begin
        err_cnt++;
        $error("CREDITS not returned: %0d of %0d", u_pipe_link.credit_ff, DEPTH);
    end

    if (err_cnt == 0)
        $display("PIPE_LINK passes (%0d transfers).", rx_cnt);

    $finish;
end

endmodule
