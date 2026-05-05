#include<bits/stdc++.h>
using namespace std;


void solve(){

    int n,x,m;
    vin>>n>>x>>m;

    int low=x,high=x;

    while(m--){
        int l,r;
        cin>>l>>r;
        if(r<low||l>high){
            continue;
        }
        low=min(low,l);
        high=max(high,r);
    }


    cout<<high-low+1<<"\n";
}

int main(){

    int t;
    cin>>t;

    while(t--){
        solve();
    }



    return 0;
}