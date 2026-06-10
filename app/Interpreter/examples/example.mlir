"builtin.module"() ({
    "func.func"() <{sym_name = "mul2", function_type = (i64) -> (i64)}> ({
    ^entry(%2 : i64):
        %3 = "arith.constant"() {value = 2 : i64} : () -> i64
        %4 = "arith.muli"(%2, %3) : (i64, i64) -> i64
        // "debug.error_env"() : () -> ()
        "func.return"(%4) : (i64) -> ()
    }) : () -> ()

    "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
        %0 = "arith.constant"() {value = 5 : i64} : () -> i64
        %1 = "func.call"(%0) {callee = @mul2} : (i64) -> i64
        "vector.print"(%1) : (i64) -> ()
        "func.return"() : () -> ()
    }) : () -> ()
}) : () -> ()