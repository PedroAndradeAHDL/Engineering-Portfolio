class uArch_sequence extends uvm_sequence #(uArch_transaction);

    `uvm_object_utils(uArch_sequence)

    function new(string name = "uArch_sequence");
        super.new(name);
    endfunction

    virtual task body();

        uArch_transaction tr;

        // --------------------------------------------------
        // CPU não é dirigida por sequence neste ambiente
        // Apenas sincronização / placeholders
        // --------------------------------------------------

        repeat (20) begin

	    tr = uArch_transaction::type_id::create("tr");

            start_item(tr);

            // não há estímulo real
            // apenas marcação de "tick" lógico se quiser debug
            // tr.Mux_WB_Out = '0;

            finish_item(tr);

            // opcional: tempo entre iterações (evita flood)
            #1;

        end

    endtask

endclass
