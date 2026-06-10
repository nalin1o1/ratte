// suspected cause: spec inconsistency with implementation, rather than bug

// trying this on newest version, it says instead:
//  mulsi_extended only takes fixed-width-integers.
// but interestingly... mului_extended happily takes indices
// crashes in generic form, but the alternative form below doesn't crash:
// module {
//     func.func @main() {
//         %c0 = arith.constant 0 : index
//         %c1 = call @foo() : () -> index
//         %sum, %overflow = arith.mulsi_extended %c0, %c1 : index
//         vector.print %sum : index
//         vector.print %overflow : index
//         return
//     }
// 
//     func.func @foo() -> index {
//         %c1 = arith.constant 1 : index
//         return %c1 : index
//     }
// }

"builtin.module"() ({
    ^bb0(): 
        "func.func"() ({
            ^bb0(): 
                %363 = "arith.constant"() {value=1 : index} : () -> (index)
                %756 = "func.call"() {callee=@func0} : () -> (index)
                %1078, %1079 = "arith.mulsi_extended"(%756, %363) : (index, index) -> (index, index)
                "vector.print"(%1078) : (index) -> ()
                "vector.print"(%1079) : (index) -> ()
                "func.return"() : () -> ()
            }) {sym_name="main", function_type=() -> ()} : () -> ()
        "func.func"() ({
            ^bb0(): 
                %c1 = arith.constant 1 : index
                "func.return"(%c1) : (index) -> ()
            }) {sym_name="func0", function_type=() -> (index)} : () -> ()
    }) : () -> ()