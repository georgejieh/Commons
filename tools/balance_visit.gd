class_name BalanceVisit
extends RefCounted
## A shop visit as a strategy sees it: coupons, Resentment, what each counter offers that
## can be bought now, and what the strategy has already done this visit.

var coupons: int = 0
var resentment: int = 0
var store: Array[BalanceOffer] = []
var market: Array[BalanceOffer] = []
## Black market purchases made this visit.
var market_bought: int = 0
var rerolled: bool = false
## True once a Directive has been bought this visit.
var directive_bought: bool = false
## True if a black market reroll is affordable and could change the counter.
var can_reroll: bool = false
