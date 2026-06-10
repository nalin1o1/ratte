"builtin.module"() ({
    ^bb0(): 
        "func.func"() ({
            ^bb0(%1 : i1, %2 : i1): 
                %3 = "arith.constant"() {value=1 : i1} : () -> (i1)
                "func.return"(%2, %3) : (i1, i1) -> ()
            }) {sym_name="func0", function_type=(i1, i1) -> (i1, i1)} : () -> ()
        "func.func"() ({
            ^bb0(%4 : i1): 
                %5 = "arith.constant"() {value=true} : () -> (i1)
                %7, %8 = "func.call"(%5, %4) {callee=@func0} : (i1, i1) -> (i1, i1)
                "func.return"(%7, %8) : (i1, i1) -> ()
            }) {sym_name="func1", function_type=(i1) -> (i1, i1)} : () -> ()
    }) : () -> ()
