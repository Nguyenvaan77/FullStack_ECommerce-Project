const initialState = {
    cart: [],
    totalPrice: 0,
    cartId: null,
    loading: false,
    pending: false,
    error: null,
};

export const cartReducer = (state = initialState, action) => {
    switch (action.type) {
        case "CART_LOADING":
            return { ...initialState, loading: true };
        case "CART_MUTATION_START":
            return { ...state, pending: true };
        case "CART_MUTATION_END":
            return { ...state, pending: false };
        case "CART_SUCCESS":
            return {
                ...state,
                cart: action.payload.products || [],
                totalPrice: action.payload.totalPrice || 0,
                cartId: action.payload.cartId,
                loading: false,
                pending: false,
                error: null,
            };
        case "CART_ERROR":
            return { ...state, loading: false, pending: false, error: action.payload };
        case "CLEAR_CART":
            return { ...initialState };
        default:
            return state;
    }
};
