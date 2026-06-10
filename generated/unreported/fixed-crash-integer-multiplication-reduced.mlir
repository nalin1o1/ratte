// the below bug has been fixed on trunk.

// the code below does not canonicalize: 
//  mlir-opt --canonicalize target.mlir
// fails with runtime error:
//  runtime error: signed integer overflow: 5523990 * 10453560008070 cannot be represented in type 'long'
// but no runtime error exists, as the operations do not overflow (at least not statically).

"builtin.module"() ({
    ^bb0(): 
        "func.func"() ({
            ^bb0(%1 : index): 
                %2 = "arith.constant"() {value=5523990 : index} : () -> (index)
                %3 = "arith.constant"() {value=1892393 : index} : () -> (index)
                %4 = "arith.muli"(%1, %2) : (index, index) -> (index)
                %5, %6 = "arith.mului_extended"(%2, %3) : (index, index) -> (index, index)
                %7 = "arith.muli"(%5, %4) : (index, index) -> (index)
                "func.return"(%7) : (index) -> ()
            }) {sym_name="main", function_type=(index) -> (index)} : () -> ()
    }) : () -> ()
